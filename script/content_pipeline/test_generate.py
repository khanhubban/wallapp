import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image

import generate
from generate import ProviderError, RENDITION_MAX, build_manifest, generate_candidates, load_key, render_webp


def png_bytes(color=(0, 0, 0), size=(36, 80)) -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", size, color).save(buf, "PNG")
    return buf.getvalue()


class FakeResp:
    def __init__(self, status=200, body=None, content=b""):
        self.status_code, self._body, self.content = status, body, content
        self.text = json.dumps(body) if body is not None else ""

    def json(self):
        if self._body is None:
            raise ValueError("not json")
        return self._body

    def raise_for_status(self):
        if self.status_code >= 400:
            raise RuntimeError(f"HTTP {self.status_code}")


class FakeHttp:
    """Stands in for the `requests` module: hands back queued responses in order."""

    def __init__(self, posts=(), gets=()):
        self.posts, self.gets, self.calls = list(posts), list(gets), []

    def post(self, url, **kw):
        self.calls.append(("POST", url, kw))
        return self.posts.pop(0)

    def get(self, url, **kw):
        self.calls.append(("GET", url, kw))
        return self.gets.pop(0)


def submitted(task_id="t", cost=None):
    body = {"id": task_id, "polling_url": f"https://poll/{task_id}"}
    if cost is not None:
        body["cost"] = cost
    return FakeResp(200, body)


def ready(png):
    return [FakeResp(200, {"status": "Ready", "result": {"sample": "https://signed/s.png"}}),
            FakeResp(200, None, content=png)]


class TestBuildManifest(unittest.TestCase):
    def test_build_manifest_shape(self):
        wps = [{
            "id": "stillscenes_1a2b3c4d",
            "label": "Aurora 01",
            "is_dark": True,
            "width": 1440,
            "height": 3120,
            "tags": ["dark"],
            "styles": ["amoled"],
            "colors": ["dark"],
        }]
        m = build_manifest("20260708-01", "https://media-staging.stillscenes.app", wps)

        self.assertEqual(m["version"], "20260708-01")
        w = m["wallpapers"][0]
        self.assertIs(w["isDark"], True)
        self.assertEqual(w["downloadRenditionPath"], "media/stillscenes_1a2b3c4d/download.webp")
        self.assertEqual(w["previewRenditionPath"], "media/stillscenes_1a2b3c4d/preview.webp")
        self.assertEqual(m["artist"]["id"], "stillscenes")
        self.assertEqual(m["folder"]["id"], "f~justadded")


class TestRenderWebp(unittest.TestCase):
    def test_render_webp_strips_metadata_and_fits_max(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = os.path.join(tmp_dir, "master.png")
            Image.new("RGB", (2000, 4000), (10, 10, 10)).save(src)
            out = os.path.join(tmp_dir, "download.webp")

            render_webp(str(src), str(out), max_w=1440, max_h=3120, quality=92)

            with Image.open(out) as im:
                im.load()
                self.assertLessEqual(im.width, 1440)
                self.assertLessEqual(im.height, 3120)
                self.assertFalse(im.info.get("exif"))
                self.assertFalse(im.info.get("icc_profile"))


class TestGenerateCandidates(unittest.TestCase):
    def run_gen(self, prompts, posts, gets):
        http = FakeHttp(posts, gets)
        with tempfile.TemporaryDirectory() as d:
            paths = generate_candidates(prompts, d, http=http, key="k", poll_every=0)
            names = [os.path.basename(p) for p in paths]
            sidecars = [json.loads(Path(p).with_suffix(".json").read_text()) for p in paths]
            sizes = [Image.open(p).size for p in paths]
        return http, names, sidecars, sizes

    def test_asks_flux3_klein_for_a_png_at_download_size(self):
        http, names, _, _ = self.run_gen(["a lake"], [submitted()], ready(png_bytes()))
        _, url, kw = http.calls[0]
        self.assertEqual(url, "https://api.bfl.ai/v1/flux-3-image-klein")
        self.assertEqual(kw["headers"]["x-key"], "k")
        body = kw["json"]
        self.assertEqual((body["width"], body["height"]), RENDITION_MAX["download"])
        self.assertEqual(body["output_format"], "png")
        # FLUX 3 Klein rejects any field it doesn't document (422).
        self.assertEqual(set(body), {"prompt", "width", "height", "seed", "output_format"})
        self.assertEqual(names, ["cand_0.png"])

    def test_keeps_waiting_past_the_old_60_second_limit(self):
        # The old loop gave up after 120 polls (~60 s); the bake-off's slowest FLUX 3 image took 65 s.
        slow = [FakeResp(200, {"status": s}) for s in ["Pending"] * 100 + ["Reasoning"] * 30 + ["Generating"] * 30]
        _, names, _, _ = self.run_gen(["a lake"], [submitted()], slow + ready(png_bytes()))
        self.assertEqual(names, ["cand_0.png"])

    def test_records_prompt_seed_model_and_cost_next_to_each_candidate(self):
        http, _, sidecars, _ = self.run_gen(["a lake"], [submitted(cost=3.6)], ready(png_bytes()))
        sent = http.calls[0][2]["json"]
        self.assertEqual(sidecars[0]["prompt"], "a lake")
        self.assertEqual(sidecars[0]["seed"], sent["seed"])
        self.assertEqual(sidecars[0]["model"], "flux-3-image-klein")
        self.assertEqual((sidecars[0]["width"], sidecars[0]["height"]), RENDITION_MAX["download"])
        self.assertEqual(sidecars[0]["bfl_cost_credits"], 3.6)

    def test_a_moderated_prompt_is_skipped_and_the_rest_still_run(self):
        posts = [submitted("1"), submitted("2")]
        gets = [FakeResp(200, {"status": "Content Moderated"})] + ready(png_bytes())
        with mock.patch("sys.stderr", new_callable=io.StringIO):
            _, names, _, _ = self.run_gen(["bad", "good"], posts, gets)
        self.assertEqual(names, ["cand_1.png"])

    def test_no_credit_stops_the_whole_batch(self):
        http = FakeHttp([FakeResp(402, {"detail": "Insufficient credits"})])
        with tempfile.TemporaryDirectory() as d, self.assertRaises(ProviderError):
            generate_candidates(["a", "b", "c"], d, http=http, key="k", poll_every=0)
        self.assertEqual(len(http.calls), 1)                      # didn't try b and c

    def test_missing_key_fails_before_any_request(self):
        http = FakeHttp()
        with tempfile.TemporaryDirectory() as d, \
                mock.patch.object(generate, "KEYFILE", Path(d) / "absent.env"), \
                mock.patch.dict(os.environ, {}, clear=True):
            with self.assertRaisesRegex(RuntimeError, "BFL_API_KEY"):
                generate_candidates(["a"], d, http=http)
        self.assertEqual(http.calls, [])


class TestLoadKey(unittest.TestCase):
    def test_key_file_is_read_and_environment_wins(self):
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "k.env"
            f.write_text("# comment\nexport BFL_API_KEY='from-file'\nOPENAI_API_KEY=\n")
            with mock.patch.dict(os.environ, {}, clear=True):
                self.assertEqual(load_key("BFL_API_KEY", f), "from-file")
                self.assertIsNone(load_key("OPENAI_API_KEY", f))  # empty value = not set
            with mock.patch.dict(os.environ, {"BFL_API_KEY": "from-env"}, clear=True):
                self.assertEqual(load_key("BFL_API_KEY", f), "from-env")


if __name__ == "__main__":
    unittest.main()
