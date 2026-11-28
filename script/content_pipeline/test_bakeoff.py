"""Offline tests for bakeoff.py. No network: providers are faked.

Run from this folder:  python3 -m unittest test_bakeoff -v
"""
import io
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image

import bakeoff as b
from test_generate import FakeHttp, FakeResp, png_bytes


class SizeAndRequests(unittest.TestCase):
    def test_size_obeys_every_documented_limit(self):
        w, h = b.WIDTH, b.HEIGHT
        self.assertEqual((w % 16, h % 16), (0, 0))              # OpenAI: multiples of 16
        self.assertEqual(w * 20, h * 9)                           # 9:20 phone shape
        self.assertLessEqual(h / w, 3)                            # OpenAI: ratio within 1:3
        self.assertGreaterEqual(w * h, 655_360)                   # OpenAI minimum pixels
        self.assertLessEqual(w * h, 2560 * 1440)                  # OpenAI: not "experimental"
        self.assertLessEqual(w * h, 4_000_000)                    # FLUX.2: up to 4 MP

    def test_bfl_body_has_only_documented_fields(self):
        body = b.bfl_body("a lake", 7)
        self.assertEqual(set(body), {"prompt", "width", "height", "seed", "output_format"})
        self.assertEqual((body["width"], body["height"], body["output_format"]), (b.WIDTH, b.HEIGHT, "png"))

    def test_openai_body_uses_custom_size_and_no_legacy_fields(self):
        body = b.openai_body("gpt-image-2.5-sunburst", "a lake")
        self.assertEqual(body["size"], f"{b.WIDTH}x{b.HEIGHT}")
        self.assertEqual(body["model"], "gpt-image-2.5-sunburst")
        self.assertNotIn("response_format", body)
        self.assertNotIn("style", body)

    def test_seed_is_stable_and_in_bfl_range(self):
        self.assertEqual(b.prompt_seed("s1"), b.prompt_seed("s1"))
        self.assertNotEqual(b.prompt_seed("s1"), b.prompt_seed("s2"))
        self.assertLess(b.prompt_seed("m5"), 2**32)


class BlindMap(unittest.TestCase):
    def test_each_row_is_a_shuffled_one_to_one_map_that_never_changes(self):
        ids, models = [p["id"] for p in b.PROMPTS], list(b.MODELS)
        m = b.blind_map(ids, models)
        for pid in ids:
            self.assertEqual(list(m[pid]), list("ABC"))
            self.assertEqual(sorted(m[pid].values()), sorted(models))
        self.assertEqual(m, b.blind_map(ids, models))
        # If every row used the same order you'd learn "C is GPT" after two rows.
        self.assertGreater(len({tuple(v.values()) for v in m.values()}), 1)


class Providers(unittest.TestCase):
    def test_bfl_polls_through_in_progress_states_and_never_sends_key_to_sample(self):
        png = png_bytes()
        http = FakeHttp(
            posts=[FakeResp(200, {"id": "t1", "polling_url": "https://poll/t1", "cost": 1.4})],
            gets=[FakeResp(200, {"status": "Pending"}),
                  FakeResp(200, {"status": "Reasoning"}),
                  FakeResp(200, {"status": "Ready", "result": {"sample": "https://signed/x.png"}, "cost": 1.4}),
                  FakeResp(200, None, content=png)])
        data, meta = b.bfl_generate(http, "https://api", "SECRET", {"prompt": "x"}, poll_every=0)
        self.assertEqual(data, png)
        self.assertEqual(meta["bfl_cost"], 1.4)
        method, url, kw = http.calls[-1]
        self.assertEqual(url, "https://signed/x.png")
        self.assertNotIn("headers", kw)                           # no x-key to the signed URL

    def test_bfl_failed_task_inside_503_body_is_reported(self):
        http = FakeHttp(posts=[FakeResp(200, {"id": "t", "polling_url": "https://poll"})],
                        gets=[FakeResp(503, {"status": "Content Moderated"})])
        with self.assertRaises(b.ProviderError) as cm:
            b.bfl_generate(http, "https://api", "k", {}, poll_every=0)
        self.assertIn("Content Moderated", str(cm.exception))
        self.assertFalse(cm.exception.fatal)                      # moderation: try the next prompt

    def test_no_credit_is_fatal_for_that_model(self):
        http = FakeHttp(posts=[FakeResp(402, {"detail": "Insufficient credits"})])
        with self.assertRaises(b.ProviderError) as cm:
            b.bfl_generate(http, "https://api", "k", {}, poll_every=0)
        self.assertTrue(cm.exception.fatal)

    def test_openai_cost_comes_from_usage(self):
        usage = {"input_tokens": 100, "output_tokens": 5000,
                 "input_tokens_details": {"text_tokens": 100, "image_tokens": 0}}
        self.assertAlmostEqual(b.openai_cost_usd(usage), 5000 * 30e-6 + 100 * 5e-6)
        self.assertIsNone(b.openai_cost_usd(None))


class Guards(unittest.TestCase):
    def test_budget_refuses_once_cap_would_be_crossed(self):
        budget = b.Budget(0.05)
        self.assertTrue(budget.try_reserve(0.02))
        self.assertTrue(budget.try_reserve(0.02))
        self.assertFalse(budget.try_reserve(0.02))
        budget.adjust(0.02, 0.0)                                  # a failed call refunds
        self.assertTrue(budget.try_reserve(0.02))

    def test_pure_black_share(self):
        im = Image.new("RGB", (10, 10), (255, 255, 255))
        im.paste((0, 0, 0), (0, 0, 10, 5))
        self.assertAlmostEqual(b.pure_black_share(im), 0.5)

    def test_key_file_is_read_and_environment_wins(self):
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "k.env"
            f.write_text("# comment\nexport BFL_API_KEY='from-file'\nOPENAI_API_KEY=\n")
            with mock.patch.dict(os.environ, {}, clear=True):
                self.assertEqual(b.load_keys(f), {"BFL_API_KEY": "from-file"})
            with mock.patch.dict(os.environ, {"BFL_API_KEY": "from-env"}, clear=True):
                self.assertEqual(b.load_keys(f)["BFL_API_KEY"], "from-env")


class EndToEnd(unittest.TestCase):
    def test_run_builds_a_blind_page_and_a_rerun_buys_nothing(self):
        calls = []

        def fake_call(model_key, prompt, keys, http):
            calls.append((prompt["id"], model_key))
            if model_key == "flux2-klein-4b" and prompt["id"] == "m3":
                raise b.ProviderError("status Content Moderated")
            return png_bytes((0, 0, 0), (b.WIDTH // 32, b.HEIGHT // 32)), {"cost_usd": 0.01}

        with tempfile.TemporaryDirectory() as d, \
                mock.patch.object(b, "call_model", fake_call), \
                mock.patch.object(b, "KEYFILE", Path(d) / "absent.env"), \
                mock.patch.dict(os.environ, {"BFL_API_KEY": "k1", "OPENAI_API_KEY": "k2"}), \
                mock.patch("sys.stdout", new_callable=io.StringIO):
            out = Path(d) / "run"
            self.assertEqual(b.main(["--out", str(out), "--only", "s1,m3"], http=object()), 0)
            self.assertEqual(len(calls), 6)

            html = (out / "index.html").read_text()
            for letter in "ABC":
                self.assertIn(f"blind/s1_{letter}.png", html)
                self.assertTrue((out / "blind" / f"s1_{letter}.png").exists())
            self.assertIn("failed", html)                         # the moderated one shows as failed
            self.assertIn("not run", html)                        # prompts outside --only
            self.assertNotIn("raw/", html)                        # real filenames would leak the model

            b.main(["--out", str(out), "--only", "s1,m3"], http=object())
            self.assertEqual(len(calls), 7)                       # only the failed image is retried

            with mock.patch.object(b, "STYLE", " reworded."):
                b.main(["--out", str(out), "--only", "s1"], http=object())
            self.assertEqual(len(calls), 10)                      # edited prompt: s1 regenerated

    def test_style_never_names_a_clock(self):
        # The 2026-11-04 trial painted a literal clock when the prompt said "so a clock can sit there".
        self.assertNotIn("clock", b.STYLE.lower())

    def test_missing_key_stops_before_any_call(self):
        with tempfile.TemporaryDirectory() as d, \
                mock.patch.object(b, "call_model", side_effect=AssertionError("must not call")), \
                mock.patch.object(b, "KEYFILE", Path(d) / "absent.env"), \
                mock.patch.dict(os.environ, {}, clear=True), \
                mock.patch("sys.stderr", new_callable=io.StringIO):
            self.assertEqual(b.main(["--out", str(Path(d) / "run")]), 2)


if __name__ == "__main__":
    unittest.main()
