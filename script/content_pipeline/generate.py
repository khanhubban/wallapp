# pip install pillow requests
import hashlib, json, os, random, sys, time
from pathlib import Path

from PIL import Image

RENDITION_MAX = {"download": (1440, 3120), "preview": (1080, 2160)}  # preview fits p~five0

def rid(seed: str) -> str:
    return "stillscenes_" + hashlib.sha256(seed.encode()).hexdigest()[:8]

def build_manifest(version: str, base_url: str, wallpapers: list) -> dict:
    wps = []
    for w in wallpapers:
        wid = w["id"]
        wps.append({
            "id": wid, "label": w["label"], "isDark": bool(w["is_dark"]),
            "width": w["width"], "height": w["height"],
            "downloadRenditionPath": f"media/{wid}/download.webp",
            "previewRenditionPath": f"media/{wid}/preview.webp",
            "styles": w.get("styles", []), "tags": w.get("tags", []), "colors": w.get("colors", []),
        })
    return {
        "version": version, "baseUrl": base_url,
        "artist": {"id": "stillscenes", "label": "StillScenes", "profileImagePath": "media/artist/stillscenes/profile.webp"},
        "folder": {"id": "f~justadded", "title": "Just Added",
                   "profileImagePath": "media/folder/justadded/profile.webp",
                   "featureBannerImagePath": "media/folder/justadded/banner.webp"},
        "wallpapers": wps,
    }

def render_webp(src_path: str, out_path: str, max_w: int, max_h: int, quality: int = 92) -> None:
    im = Image.open(src_path).convert("RGB")           # drop alpha; opaque
    im.thumbnail((max_w, max_h), Image.LANCZOS)        # fit within max, preserve aspect
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    # No exif/icc passed → metadata stripped. q92 + method=6 to limit dark-gradient banding.
    im.save(out_path, "WEBP", quality=quality, method=6)

# Chosen by the 2026-11-04 blind bake-off (bakeoff.py) over FLUX.2 [klein] 4B. Request shape from
# docs.bfl.ml/api-reference/utility/generate-an-image-with-flux-3-klein.md (read 2026-11-04).
FLUX_MODEL = "flux-3-image-klein"
FLUX_ENDPOINT = f"https://api.bfl.ai/v1/{FLUX_MODEL}"
KEYFILE = Path.home() / ".config" / "stillscenes" / "keys.env"
# Same answer on every retry (bad key, no credit, no access, wrong URL, rejected body): stop.
FATAL_HTTP = {401, 402, 403, 404, 422}
BFL_IN_PROGRESS = {"Pending", "Reasoning", "Generating"}


class ProviderError(Exception):
    def __init__(self, message: str, status: int | None = None):
        super().__init__(message)
        self.status = status
        self.fatal = status in FATAL_HTTP


def load_key(name: str, path: Path | None = None) -> str | None:
    """The environment wins; otherwise read KEY=value lines from the key file. Never printed."""
    if os.environ.get(name):
        return os.environ[name]
    path = path or KEYFILE
    if not path.exists():
        return None
    for line in path.read_text().splitlines():
        k, sep, v = line.strip().partition("=")
        if sep and k.strip().removeprefix("export ").strip() == name:
            return v.strip().strip('"').strip("'") or None
    return None


def bfl_generate(http, url: str, key: str, body: dict, poll_every: float = 1.0, timeout_s: float = 300):
    """Submit one BFL job and wait for it. Returns (image bytes, cost info)."""
    headers = {"x-key": key, "accept": "application/json"}
    r = http.post(url, headers=headers, json=body, timeout=60)
    if r.status_code != 200:
        raise ProviderError(f"submit HTTP {r.status_code}: {r.text[:300]}", r.status_code)
    sub = r.json()
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        time.sleep(poll_every)
        p = http.get(sub["polling_url"], headers=headers, timeout=60)
        try:
            res = p.json()          # a failed task can arrive as HTTP 503 with a normal JSON body
        except ValueError:
            continue
        status = res.get("status")
        if status == "Ready":
            # Signed URL, valid 1 hour for FLUX 3. The docs say not to send x-key to it.
            img = http.get(res["result"]["sample"], timeout=120)
            img.raise_for_status()
            return img.content, {"bfl_cost": sub.get("cost"), "bfl_settled_cost": res.get("cost"),
                                 "bfl_output_mp": sub.get("output_mp")}
        if status not in BFL_IN_PROGRESS:
            raise ProviderError(f"status {status}", None)
    raise ProviderError(f"no image after {timeout_s:.0f}s", None)


def generate_candidates(prompts: list, out_dir: str, http=None, key=None, poll_every: float = 1.0) -> list:
    """One FLUX 3 Image Klein candidate per prompt, made at the full download size so it needs
    no upscaling. Writes cand_<i>.png plus cand_<i>.json (prompt, seed, model, cost) so a chosen
    master can always be traced back to what made it. A moderated prompt is skipped; a bad key
    or empty balance stops the batch."""
    key = key or load_key("BFL_API_KEY")
    if not key:
        raise RuntimeError(f"BFL_API_KEY is not set and not in {KEYFILE}")
    if http is None:
        import requests as http
    width, height = RENDITION_MAX["download"]
    rng = random.SystemRandom()
    results = []
    for i, prompt in enumerate(prompts):
        seed = rng.randrange(2**32)
        body = {"prompt": prompt, "width": width, "height": height, "seed": seed, "output_format": "png"}
        try:
            data, meta = bfl_generate(http, FLUX_ENDPOINT, key, body, poll_every=poll_every)
        except ProviderError as e:
            if e.fatal:
                raise
            print(f"skip prompt {i}: {e}", file=sys.stderr)
            continue
        p = os.path.join(out_dir, f"cand_{i}.png")
        with open(p, "wb") as f:
            f.write(data)
        provenance = {"prompt": prompt, "seed": seed, "model": FLUX_MODEL, "width": width,
                      "height": height, "bfl_cost_credits": meta.get("bfl_cost")}
        with open(os.path.join(out_dir, f"cand_{i}.json"), "w") as f:
            json.dump(provenance, f, indent=2)
        results.append(p)
    return results

# Curation is manual: copy each chosen candidate to masters/<id>/original.png (it is already at
# download size), then render + emit the manifest. See README.md.
if __name__ == "__main__":
    print("See README.md — curate masters/, then call build_manifest + render_webp per wallpaper.")
