#!/usr/bin/env python3
"""Blind image-model bake-off for StillScenes wallpapers.

Runs the same 10 prompts (5 scenic, 5 minimal) through several image models at one
phone-shaped size, then writes a phone-friendly page. Each row shows one prompt's
images as A/B/C in a shuffled order. Pick a favourite per row, then press Reveal.

  python3 bakeoff.py --dry-run                   # plan + cost estimate, no network
  python3 bakeoff.py --out DIR --only s1         # smoke test: one prompt, every model
  python3 bakeoff.py --out DIR                   # everything (skips images already made)
  python3 bakeoff.py --out DIR --html-only       # rebuild the page from what exists

API keys come from the environment or from ~/.config/stillscenes/keys.env
(KEY=value lines): BFL_API_KEY, OPENAI_API_KEY. Keys are never printed.
The BFL client and key loading are shared with generate.py.

API shapes checked against the vendors' docs on 2026-11-04:
  BFL     docs.bfl.ml/api-reference/utility/generate-an-image-with-flux-3-klein.md
          docs.bfl.ml/api-reference/models/generate-or-edit-an-image-with-flux2-[klein]-4b.md
  OpenAI  developers.openai.com/api/reference/resources/images/methods/generate
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import os
import random
import shutil
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageChops

from generate import KEYFILE, ProviderError, bfl_generate, load_key

# 9:20 portrait. Picked to satisfy every model's documented limits at once: both sides are
# multiples of 16 (OpenAI), the pixel count stays at or under 2560x1440 (above that OpenAI
# calls output "experimental"), and it is under FLUX.2's 4 MP ceiling.
WIDTH, HEIGHT = 1152, 2560
RUN_ID = "2026-11-04"
LETTERS = "ABCDEFGH"

# Never name the thing the empty space is *for* (a clock, a widget): the 2026-11-04 trial
# painted a literal wall clock into the sky. Describe the emptiness itself.
STYLE = (" Vertical phone wallpaper, full-bleed. No text, letters, logos, watermark, signature,"
         " border or people. The top third of the frame is simple: mostly open sky or empty space.")

# Each minimal prompt also probes a known wallpaper failure: m1 gradient banding,
# m2/m5 large empty areas, m3 true black for AMOLED screens (the catalog has an "amoled" style).
PROMPTS = [
    {"id": "s1", "group": "scenic", "text": "Alpine lake at dawn, glassy water mirroring snow-capped peaks, first pink light on the summits, thin mist drifting over the water."},
    {"id": "s2", "group": "scenic", "dark": True, "text": "Aurora borealis over a frozen fjord at night, ribbons of green and violet, deep black sky with faint stars, dark mountain silhouettes."},
    {"id": "s3", "group": "scenic", "text": "Misty pine valley at sunrise, layered ridgelines fading into fog, warm golden light raking through the trees."},
    {"id": "s4", "group": "scenic", "text": "Desert dunes at golden hour, sweeping wind-carved ridges, long soft shadows, clean gradient sky."},
    {"id": "s5", "group": "scenic", "text": "Black sand beach with tall sea stacks under a moody overcast sky, soft surf, muted cool tones."},
    {"id": "m1", "group": "minimal", "text": "A single smooth gradient from deep navy at the top to warm peach at the bottom, nothing else, very subtle grain."},
    {"id": "m2", "group": "minimal", "text": "A lone bare tree on a gentle snowy hill, vast white negative space, pale winter sky."},
    {"id": "m3", "group": "minimal", "dark": True, "text": "One thin glowing ember-orange arc on a pure black background, true black everywhere else."},
    {"id": "m4", "group": "minimal", "text": "Overlapping paper-cut circles in muted sage, sand and terracotta, soft drop shadows, flat and calm."},
    {"id": "m5", "group": "minimal", "text": "A calm ocean horizon low in the frame, a small crescent moon, muted blue-grey palette, lots of empty sky."},
]

# est_usd is only for the budget guard and the dry-run estimate. FLUX.2 klein 4B: $0.014 first
# MP + $0.001/MP. FLUX 3 Klein: the 2k tier ($0.014). GPT Image 2.5: token-billed with no
# per-image table, so this is a deliberately high guess; real cost comes from the response's usage.
MODELS = {
    "flux2-klein-4b": {"label": "FLUX.2 Klein 4B (what wallapp uses today)", "provider": "bfl",
                       "url": "https://api.bfl.ai/v1/flux-2-klein-4b", "est_usd": 0.016},
    "flux3-image-klein": {"label": "FLUX 3 Image Klein", "provider": "bfl",
                          "url": "https://api.bfl.ai/v1/flux-3-image-klein", "est_usd": 0.014},
    "gpt-image-2.5-sunburst": {"label": "GPT Image 2.5 Sunburst (quality: high)", "provider": "openai",
                               "url": "https://api.openai.com/v1/images/generations", "est_usd": 0.20},
}
KEY_FOR = {"bfl": "BFL_API_KEY", "openai": "OPENAI_API_KEY"}

# OpenAI GPT Image 2.5, USD per token (docs: $30/M image output, $8/M image input, $5/M text input).
OPENAI_OUT_IMAGE, OPENAI_IN_IMAGE, OPENAI_IN_TEXT = 30e-6, 8e-6, 5e-6


def load_keys(path: Path | None = None) -> dict:
    """{name: key} for every provider key that is set (environment first, then the key file)."""
    return {k: v for k in KEY_FOR.values() if (v := load_key(k, path or KEYFILE))}


def prompt_seed(pid: str) -> int:
    """Fixed per prompt so a FLUX image can be regenerated exactly. Fits BFL's 0..2^32-1."""
    return int(hashlib.sha256(f"{RUN_ID}-{pid}".encode()).hexdigest()[:8], 16)


def blind_map(prompt_ids: list[str], model_keys: list[str]) -> dict[str, dict[str, str]]:
    """{prompt_id: {letter: model_key}}, shuffled per prompt and identical on every run
    (string seeds are hashed with SHA-512 by `random`, so PYTHONHASHSEED does not affect them)."""
    out = {}
    for pid in prompt_ids:
        order = sorted(model_keys)
        random.Random(f"{RUN_ID}-{pid}").shuffle(order)
        out[pid] = {LETTERS[i]: m for i, m in enumerate(order)}
    return out


def bfl_body(prompt_text: str, seed: int) -> dict:
    # Only fields both klein endpoints document. FLUX 3 Klein sets additionalProperties:false,
    # so any extra field is a 422.
    return {"prompt": prompt_text, "width": WIDTH, "height": HEIGHT, "seed": seed, "output_format": "png"}


def openai_body(model: str, prompt_text: str) -> dict:
    # No response_format/style: the reference marks both unsupported for GPT image models.
    return {"model": model, "prompt": prompt_text, "size": f"{WIDTH}x{HEIGHT}",
            "quality": "high", "n": 1, "output_format": "png"}


def openai_cost_usd(usage: dict | None) -> float | None:
    if not usage:
        return None
    details = usage.get("input_tokens_details") or {}
    text_in = details.get("text_tokens", usage.get("input_tokens", 0))
    image_in = details.get("image_tokens", 0)
    return usage.get("output_tokens", 0) * OPENAI_OUT_IMAGE + text_in * OPENAI_IN_TEXT + image_in * OPENAI_IN_IMAGE


def openai_generate(http, url: str, key: str, body: dict, timeout_s: float = 300):
    r = http.post(url, headers={"Authorization": f"Bearer {key}"}, json=body, timeout=timeout_s)
    if r.status_code != 200:
        raise ProviderError(f"HTTP {r.status_code}: {r.text[:300]}", r.status_code)
    j = r.json()
    usage = j.get("usage")
    return base64.b64decode(j["data"][0]["b64_json"]), {"usage": usage, "cost_usd": openai_cost_usd(usage)}


def full_prompt(prompt: dict) -> str:
    return prompt["text"] + STYLE


def request_fingerprint(model_key: str, prompt: dict) -> str:
    """Changes whenever anything we'd send changes, so an edited prompt is regenerated
    instead of silently reusing the image made from the old wording."""
    sent = {"model": model_key, "prompt": full_prompt(prompt), "size": [WIDTH, HEIGHT],
            "seed": prompt_seed(prompt["id"])}
    return hashlib.sha256(json.dumps(sent, sort_keys=True).encode()).hexdigest()[:16]


def call_model(model_key: str, prompt: dict, keys: dict, http):
    m = MODELS[model_key]
    text = full_prompt(prompt)
    if m["provider"] == "bfl":
        return bfl_generate(http, m["url"], keys["BFL_API_KEY"], bfl_body(text, prompt_seed(prompt["id"])))
    return openai_generate(http, m["url"], keys["OPENAI_API_KEY"], openai_body(model_key, text))


class Budget:
    """Reserve an estimate before each paid call, then swap it for the real cost."""

    def __init__(self, cap_usd: float):
        self.cap, self.committed, self.lock = cap_usd, 0.0, threading.Lock()

    def try_reserve(self, usd: float) -> bool:
        with self.lock:
            if self.committed + usd > self.cap:
                return False
            self.committed += usd
            return True

    def adjust(self, reserved: float, actual: float) -> None:
        with self.lock:
            self.committed += actual - reserved


class Ctx:
    def __init__(self, out: Path, keys: dict, http, budget: Budget, results: dict):
        self.out, self.keys, self.http, self.budget, self.results = out, keys, http, budget, results
        self.prompt_by_id = {p["id"]: p for p in PROMPTS}
        self.dead: dict[str, str] = {}
        self.lock = threading.Lock()

    def record(self, name: str, entry: dict) -> None:
        with self.lock:
            self.results[name] = entry
            (self.out / "results.json").write_text(json.dumps(self.results, indent=2))


def run_job(pid: str, model_key: str, ctx: Ctx) -> None:
    name = f"{pid}__{model_key}"
    raw = ctx.out / "raw" / f"{name}.png"
    prev = ctx.results.get(name)
    fp = request_fingerprint(model_key, ctx.prompt_by_id[pid])
    if prev and prev.get("ok") and prev.get("fingerprint") == fp and raw.exists():
        return                                   # this exact request is already paid for
    if model_key in ctx.dead:
        ctx.record(name, {"ok": False, "error": f"skipped after earlier {ctx.dead[model_key]}"})
        return
    est = MODELS[model_key]["est_usd"]
    if not ctx.budget.try_reserve(est):
        ctx.record(name, {"ok": False, "error": "skipped: budget cap reached"})
        return
    t0, spent = time.monotonic(), None
    try:
        data, meta = call_model(model_key, ctx.prompt_by_id[pid], ctx.keys, ctx.http)
        spent = meta.get("cost_usd") if meta.get("cost_usd") is not None else est
        im = Image.open(io.BytesIO(data))
        im.load()
        im.convert("RGB").save(raw, "PNG")
        ctx.budget.adjust(est, spent)
        secs = time.monotonic() - t0
        ctx.record(name, {"ok": True, "fingerprint": fp, "seconds": round(secs, 1),
                          "size": f"{im.width}x{im.height}", **meta})
        print(f"  ok    {pid} {model_key} {im.width}x{im.height} {secs:.0f}s", flush=True)
    except Exception as e:  # noqa: BLE001 — one bad image must not stop the other 29
        ctx.budget.adjust(est, spent or 0.0)    # BFL and OpenAI don't bill rejected/failed requests
        status = getattr(e, "status", None)
        if getattr(e, "fatal", False):
            ctx.dead.setdefault(model_key, f"HTTP {status}")
        ctx.record(name, {"ok": False, "error": str(e)[:300], "status": status})
        print(f"  FAIL  {pid} {model_key}: {str(e)[:200]}", flush=True)


def pure_black_share(im: Image.Image, threshold: int = 3) -> float:
    """Share of pixels whose R, G and B are all <= threshold, so the pixel is (nearly) off on OLED."""
    lut = [255 if v <= threshold else 0 for v in range(256)]
    r, g, b = (ch.point(lut) for ch in im.convert("RGB").split())
    mask = ImageChops.multiply(ImageChops.multiply(r, g), b)
    return mask.histogram()[255] / (im.width * im.height)


def build_page(out: Path, results: dict) -> Path:
    mapping = blind_map([p["id"] for p in PROMPTS], list(MODELS))
    for d in ("blind", "thumbs"):
        (out / d).mkdir(parents=True, exist_ok=True)
    rows = []
    for p in PROMPTS:
        tiles = []
        for letter, mk in mapping[p["id"]].items():
            name = f"{p['id']}__{mk}"
            raw, r = out / "raw" / f"{name}.png", results.get(name)
            if not (r and r.get("ok") and raw.exists()):
                tiles.append({"letter": letter, "error": "failed" if r else "not run"})
                continue
            stem = f"{p['id']}_{letter}"
            blind = out / "blind" / f"{stem}.png"   # blind name, so the URL bar can't give it away
            blind.unlink(missing_ok=True)
            try:
                os.link(raw, blind)                  # hard link: no second copy on disk
            except OSError:
                shutil.copy2(raw, blind)
            im = Image.open(raw)
            thumb = im.convert("RGB")
            thumb.thumbnail((432, 960), Image.LANCZOS)
            thumb.save(out / "thumbs" / f"{stem}.jpg", "JPEG", quality=82)
            tile = {"letter": letter, "img": f"blind/{stem}.png", "thumb": f"thumbs/{stem}.jpg"}
            if p.get("dark"):
                tile["black"] = round(pure_black_share(im), 3)
            tiles.append(tile)
        rows.append({"id": p["id"], "group": p["group"], "text": p["text"], "tiles": tiles})
    reveal = {pid: {l: MODELS[mk]["label"] for l, mk in mp.items()} for pid, mp in mapping.items()}
    (out / "key.json").write_text(json.dumps(reveal, indent=2))
    data = json.dumps({"rows": rows, "reveal": reveal, "style": STYLE.strip(),
                       "size": f"{WIDTH}x{HEIGHT}"}).replace("</", "<\\/")
    page = out / "index.html"
    page.write_text(PAGE.replace("__RUN__", RUN_ID).replace("__DATA__", data))
    return page


def summary(results: dict) -> str:
    lines = []
    for mk in MODELS:
        rs = [v for k, v in results.items() if k.endswith(f"__{mk}")]
        ok = [r for r in rs if r.get("ok")]
        line = f"  {mk:24} {len(ok)} ok / {len(rs) - len(ok)} failed"
        usd = [r["cost_usd"] for r in ok if r.get("cost_usd") is not None]
        bfl = [r["bfl_cost"] for r in ok if r.get("bfl_cost") is not None]
        if usd:
            line += f"   ${sum(usd):.3f} from token usage"
        if bfl:
            line += f"   BFL-reported cost total {sum(bfl):g} (raw units)"
        lines.append(line)
    return "\n".join(lines)


def main(argv=None, http=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, help="output folder (images, page, results.json)")
    ap.add_argument("--dry-run", action="store_true", help="print the plan and cost estimate; no network")
    ap.add_argument("--html-only", action="store_true", help="rebuild the page from existing images")
    ap.add_argument("--only", help="comma-separated prompt ids, e.g. s1,m3")
    ap.add_argument("--models", help="comma-separated model keys (default: all)")
    ap.add_argument("--max-usd", type=float, default=5.0, help="stop starting new calls past this (default 5)")
    ap.add_argument("--workers", type=int, default=4)
    args = ap.parse_args(argv)

    ids = [p["id"] for p in PROMPTS]
    wanted = args.only.split(",") if args.only else ids
    if bad := [w for w in wanted if w not in ids]:
        ap.error(f"unknown prompt id(s) {bad}; valid: {ids}")
    models = args.models.split(",") if args.models else list(MODELS)
    if bad := [m for m in models if m not in MODELS]:
        ap.error(f"unknown model(s) {bad}; valid: {list(MODELS)}")
    prompts = [p for p in PROMPTS if p["id"] in wanted]

    if args.dry_run:
        print(f"Plan: {len(prompts)} prompts x {len(models)} models = {len(prompts) * len(models)} images at {WIDTH}x{HEIGHT}")
        total = 0.0
        for m in models:
            cost = MODELS[m]["est_usd"] * len(prompts)
            total += cost
            print(f"  {m:24} {MODELS[m]['label']:42} ~${MODELS[m]['est_usd']:.3f} each  ~${cost:.2f}")
        print(f"Estimated total ~${total:.2f} (hard cap ${args.max_usd:.2f})")
        keys = load_keys()
        for k in sorted({KEY_FOR[MODELS[m]['provider']] for m in models}):
            print(f"  {k}: {'found' if k in keys else 'MISSING'}")
        return 0

    if not args.out:
        ap.error("--out is required unless --dry-run")
    out = args.out.expanduser()
    (out / "raw").mkdir(parents=True, exist_ok=True)
    results_path = out / "results.json"
    results = json.loads(results_path.read_text()) if results_path.exists() else {}

    if not args.html_only:
        keys = load_keys()
        missing = sorted({KEY_FOR[MODELS[m]["provider"]] for m in models} - set(keys))
        if missing:
            print(f"Missing {', '.join(missing)}. Add KEY=value lines to {KEYFILE}", file=sys.stderr)
            return 2
        if http is None:
            import requests as http
        ctx = Ctx(out, keys, http, Budget(args.max_usd), results)
        jobs = [(p["id"], m) for p in prompts for m in models]
        print(f"Generating {len(jobs)} images (cap ${args.max_usd:.2f}) ...", flush=True)
        with ThreadPoolExecutor(max_workers=args.workers) as pool:
            list(pool.map(lambda j: run_job(*j, ctx), jobs))
        results = ctx.results
        print(summary(results))

    page = build_page(out, results)
    print(f"page: {page}")
    return 0


PAGE = r"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>StillScenes model bake-off</title>
<style>
:root{color-scheme:dark}
body{margin:0;font:15px/1.45 system-ui,-apple-system,sans-serif;background:#0d0d0d;color:#eee}
header,section{padding:14px}
h1{font-size:18px;margin:0 0 6px}
.note{color:#aaa;font-size:13px;margin:4px 0}
section{border-top:1px solid #262626}
.prompt{color:#bbb;font-size:13px;margin:4px 0 10px}
.tag{font-size:11px;text-transform:uppercase;letter-spacing:.06em;color:#8ab;margin-right:6px}
html,body{overflow-x:hidden}
.tiles{display:grid;gap:8px}
.tile{display:flex;flex-direction:column;gap:4px;min-width:0}
.tile img{width:100%;aspect-ratio:9/20;object-fit:cover;border-radius:10px;background:#1c1c1c;display:block}
.fail{aspect-ratio:9/20;border-radius:10px;background:#2a1717;color:#e99;display:grid;place-items:center;font-size:12px}
.meta{font-size:11px;color:#888;display:flex;justify-content:space-between}
button.pick{font:inherit;font-size:13px;padding:7px;border-radius:8px;border:1px solid #444;background:#1a1a1a;color:#eee}
button.pick.on{background:#245c36;border-color:#4a9;color:#fff}
.model{font-size:12px;color:#fc6;min-height:1em}
#reveal{font:inherit;padding:11px 16px;border-radius:10px;border:0;background:#fc6;color:#111;font-weight:600}
#tally{margin-top:12px;font-size:14px;line-height:1.7}
</style></head><body>
<header>
<h1>StillScenes model bake-off</h1>
<div class="note">Same prompt, different model, in a new order on every row. Tap an image to open it full size (best: save it and set it as your wallpaper). Pick your favourite in each row, then press Reveal at the bottom.</div>
<div class="note" id="style"></div>
</header>
<main id="rows"></main>
<section><button id="reveal">Reveal models</button><div id="tally"></div></section>
<script>
const DATA = __DATA__;
const KEY = "stillscenes-bakeoff-__RUN__";
const picks = JSON.parse(localStorage.getItem(KEY) || "{}");
document.getElementById("style").textContent =
  "Every prompt also ends with: “" + DATA.style + "”  Size " + DATA.size + ".";
const main = document.getElementById("rows");
const SHOWN = new Set();
for (const row of DATA.rows) {
  const s = document.createElement("section");
  s.innerHTML = '<span class="tag"></span><b></b><div class="prompt"></div><div class="tiles"></div>';
  s.querySelector(".tag").textContent = row.group;
  s.querySelector("b").textContent = row.id;
  s.querySelector(".prompt").textContent = row.text;
  const tiles = s.querySelector(".tiles");
  // A model that was never run is left out entirely, so the others get the width.
  const shown = row.tiles.filter(t => t.error !== "not run");
  tiles.style.gridTemplateColumns = "repeat(" + Math.max(shown.length, 1) + ", minmax(0, 1fr))";
  for (const t of shown) SHOWN.add(row.id + ":" + t.letter);
  for (const t of shown) {
    const d = document.createElement("div");
    d.className = "tile";
    if (t.error) {
      d.innerHTML = '<div class="fail">' + t.letter + ': ' + t.error + '</div>';
    } else {
      const black = t.black == null ? "" : Math.round(t.black * 100) + "% true black";
      d.innerHTML = '<a href="' + t.img + '" target="_blank"><img loading="lazy" src="' + t.thumb + '" alt="' + t.letter + '"></a>' +
        '<div class="meta"><b>' + t.letter + '</b><span>' + black + '</span></div>' +
        '<button class="pick" data-row="' + row.id + '" data-letter="' + t.letter + '">Pick ' + t.letter + '</button>';
    }
    d.insertAdjacentHTML("beforeend", '<div class="model" data-row="' + row.id + '" data-letter="' + t.letter + '"></div>');
    tiles.appendChild(d);
  }
  main.appendChild(s);
}
function paint() {
  document.querySelectorAll("button.pick").forEach(b =>
    b.classList.toggle("on", picks[b.dataset.row] === b.dataset.letter));
}
document.addEventListener("click", e => {
  const b = e.target.closest("button.pick");
  if (!b) return;
  picks[b.dataset.row] = b.dataset.letter;
  localStorage.setItem(KEY, JSON.stringify(picks));
  paint();
});
document.getElementById("reveal").onclick = () => {
  document.querySelectorAll(".model").forEach(m => { m.textContent = DATA.reveal[m.dataset.row][m.dataset.letter]; });
  const tally = {};
  for (const key of SHOWN) {
    const [row, letter] = key.split(":");
    tally[DATA.reveal[row][letter]] = 0;
  }
  for (const [row, letter] of Object.entries(picks)) {
    const label = DATA.reveal[row] && DATA.reveal[row][letter];
    if (label) tally[label] += 1;
  }
  const lines = Object.entries(tally).sort((a, b) => b[1] - a[1]).map(([l, c]) => l + ": " + c);
  document.getElementById("tally").innerHTML = "<b>Your favourites (" + Object.keys(picks).length +
    " of " + DATA.rows.length + " rows picked)</b><br>" + lines.join("<br>");
};
paint();
</script>
</body></html>
"""

if __name__ == "__main__":
    sys.exit(main())
