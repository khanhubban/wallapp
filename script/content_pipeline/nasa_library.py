#!/usr/bin/env python3
"""Turn the chosen NASA photos into StillScenes library entries, ready for the Kotlin publisher.

  python3 nasa_library.py --picker DIR --stage DIR --masters DIR --version 20261104-01

  --picker   folder nasa_candidates.py wrote (candidates.json, previews/)
  --stage    folder holding the current manifest.json and media/ (from stage_prod_publish.py);
             NASA renditions and artist images are added beside them and manifest.json is rewritten
  --masters  where full-resolution masters/<id>/original.png + original.json are written (archive)

Which photos ship, and the name each one gets, live in nasa_library.json next to this file.

Credit (decided 2026-11-04): every photo is credited "NASA"; where NASA names the photographer
it is "<Name> / NASA". Each credit is its own artist, so the app's existing artist line under a
wallpaper shows it. NASA's media rules: acknowledge NASA as the source, and never imply
endorsement, so a collection is never called "official" or "NASA ...". The NASA insignia is
never used: artist profile images are crops of the photos themselves.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageOps, ImageStat

from generate import RENDITION_MAX, render_webp
from nasa_candidates import ASSETS, load_rejects, portrait_size, rights_problem

TARGET_W, TARGET_H = RENDITION_MAX["download"]           # 1440 x 3120
LIBRARY_FILE = Path(__file__).with_name("nasa_library.json")
PROFILE_SIZE = 512                                       # matches media/artist/stillscenes/profile.webp

_NAME = r"([A-Z][a-z]+(?: [A-Z][a-z]+){1,2})"
_BY_ASTRONAUT = re.compile(
    r"\b(?:photographed|pictured|taken|captured)\s+by\s+NASA astronaut"
    r"(?:\s+and\s+Expedition\s+\d+\s+(?:Flight Engineer|Commander))?\s+" + _NAME)
_ASTRONAUT_CAPTURED = re.compile(r"\bNASA astronaut\s+" + _NAME + r"\b[^.]{0,120}?\b(?:captured|photographed|took)\b")
_CREDIT_LINE = re.compile(r"\bCredit:\s*NASA\s*/\s*" + _NAME)


def photographer_of(m: dict) -> str | None:
    """The photographer NASA names for this photo, or None. Metadata first, then the caption."""
    if name := (m.get("photographer") or "").strip():
        return name
    text = " ".join((m.get("description") or "").split())
    for pattern in (_CREDIT_LINE, _BY_ASTRONAUT, _ASTRONAUT_CAPTURED):
        if hit := pattern.search(text):
            return hit.group(1)
    return None


def credit_for(name: str | None) -> tuple[str, str]:
    """(artist id, credit label) for a photo."""
    if not name:
        return "nasa", "NASA"
    return "nasa-" + re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-"), f"{name} / NASA"


def render_master(im: Image.Image, crop_left_frac: float) -> Image.Image:
    """The full-height phone-shaped slice the picker showed, at exactly download size."""
    im = im.convert("RGB")
    cw, ch = portrait_size(*im.size)
    left = min(round(crop_left_frac * im.width), im.width - cw)
    top = (im.height - ch) // 2
    return im.crop((left, top, left + cw, top + ch)).resize((TARGET_W, TARGET_H), Image.LANCZOS)


def is_dark(im: Image.Image) -> bool:
    return ImageStat.Stat(im.convert("L")).mean[0] < 60


def wallpaper_entry(nasa_id: str, label: str, topic: str, credit: tuple[str, str], dark: bool) -> dict:
    wid = f"nasa_{nasa_id}"
    return {
        "id": wid, "label": label, "isDark": dark, "width": TARGET_W, "height": TARGET_H,
        "downloadRenditionPath": f"media/{wid}/download.webp",
        "previewRenditionPath": f"media/{wid}/preview.webp",
        "styles": ["photography"] + (["amoled"] if dark else []),
        "tags": [topic, "earth", "space", "nature"],
        "colors": ["dark"] if dark else ["nature"],
        "artistId": credit[0],
        "credit": credit[1],                 # provenance for people; the publisher ignores it
    }


def crop_for(photo: dict, candidate: dict) -> float:
    """A crop fixed during review (nasa_library.json) wins over the picker's automatic one."""
    return photo.get("crop_left_frac", candidate["crop_left_frac"])


def add_to_manifest(manifest: dict, entries: list[dict], version: str, collection_label: str) -> dict:
    """New photos first (they're the newest), then everything already in the library."""
    already = {w["id"] for w in manifest["wallpapers"]} & {e["id"] for e in entries}
    if already:
        raise ValueError(f"already in the manifest: {sorted(already)}; start from a fresh stage")
    if re.search(r"\b(official|nasa)\b", collection_label, re.I):
        raise ValueError(f"collection label {collection_label!r} could imply NASA endorsement")
    # A later batch re-uses artists an earlier one added; listing them twice fails checkArtists().
    known = {manifest["artist"]["id"]} | {a["id"] for a in manifest.get("artists", [])}
    artists: dict[str, dict] = {}
    for e in entries:
        if e["artistId"] in known:
            continue
        artists.setdefault(e["artistId"], {
            "id": e["artistId"], "label": e["credit"],
            "profileImagePath": f"media/artist/{e['artistId']}/profile.webp",
            "collectionLabel": collection_label if e["artistId"] == "nasa" else None,
        })
    out = dict(manifest)
    out["version"] = version
    out["wallpapers"] = entries + list(manifest["wallpapers"])
    out["artists"] = list(manifest.get("artists", [])) + list(artists.values())
    return out


# ---------------------------------------------------------------- network + files (not unit tested)

def _orig_url(http, nasa_id: str) -> str:
    r = http.get(f"https://images-api.nasa.gov/asset/{nasa_id}", timeout=60)
    r.raise_for_status()
    hrefs = [i["href"] for i in r.json()["collection"]["items"]]
    orig = [h for h in hrefs if "~orig." in h]
    if not orig:
        raise RuntimeError(f"{nasa_id}: no ~orig asset in {hrefs}")
    return orig[0].replace("http://", "https://")


def _profile(master: Image.Image) -> Image.Image:
    side = master.width
    top = (master.height - side) // 2
    return master.crop((0, top, side, top + side)).resize((PROFILE_SIZE, PROFILE_SIZE), Image.LANCZOS)


def main() -> int:
    import requests

    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--picker", type=Path, required=True)
    ap.add_argument("--stage", type=Path, required=True)
    ap.add_argument("--masters", type=Path, required=True)
    ap.add_argument("--version", required=True)
    args = ap.parse_args()

    library = json.loads(LIBRARY_FILE.read_text())
    cands = {c["nasa_id"]: c for c in json.loads((args.picker / "candidates.json").read_text())}
    rejects = load_rejects()
    cache = args.picker / "originals"
    cache.mkdir(exist_ok=True)
    http = requests.Session()
    http.headers["User-Agent"] = "stillscenes-content-pipeline/1.0"

    chosen = library["photos"]
    for p in chosen:                                       # refuse anything a check has ruled out
        c = cands[p["nasa_id"]]
        if p["nasa_id"] in rejects:
            sys.exit(f"{p['nasa_id']} is in nasa_rejects.json: {rejects[p['nasa_id']]}")
        if why := rights_problem(c):
            sys.exit(f"{p['nasa_id']}: {why}")

    def one(p: dict) -> dict:
        nasa_id = p["nasa_id"]
        c = cands[nasa_id]
        src = cache / f"{nasa_id}~orig.jpg"
        if not src.exists():
            r = http.get(_orig_url(http, nasa_id), timeout=300)
            r.raise_for_status()
            src.write_bytes(r.content)
        im = ImageOps.exif_transpose(Image.open(src))
        preview = Image.open(args.picker / "previews" / f"{nasa_id}.jpg")
        if abs(im.width / im.height - preview.width / preview.height) > 0.01:
            raise RuntimeError(f"{nasa_id}: original {im.size} is not the shape of the preview {preview.size}")
        crop = crop_for(p, c)
        master = render_master(im, crop)
        credit = credit_for(photographer_of(c))
        mdir = args.masters / f"nasa_{nasa_id}"
        mdir.mkdir(parents=True, exist_ok=True)
        master.save(mdir / "original.png")
        (mdir / "original.json").write_text(json.dumps({
            "source": "NASA Image and Video Library", "nasa_id": nasa_id, "title": c["title"],
            "date": c.get("date"), "photographer": photographer_of(c), "credit": credit[1],
            "original_url": f"{ASSETS}/{nasa_id}/{nasa_id}~orig.jpg", "original_size": list(im.size),
            "crop_left_frac": crop, "label": p["label"],
        }, indent=2, ensure_ascii=False) + "\n")
        entry = wallpaper_entry(nasa_id, p["label"], c["query"], credit, is_dark(master))
        for kind in ("download", "preview"):
            render_webp(str(mdir / "original.png"), str(args.stage / entry[f"{kind}RenditionPath"]),
                        *RENDITION_MAX[kind])
        print(f"  {nasa_id}  {p['label']}  [{credit[1]}]", file=sys.stderr)
        return entry

    with ThreadPoolExecutor(max_workers=4) as pool:
        entries = list(pool.map(one, chosen))

    # One profile image per credit, cropped from a photo of theirs. Never the NASA insignia.
    pick = {library["nasa_profile_photo"]: "nasa"}
    for e in entries:
        if e["artistId"] != "nasa":
            pick.setdefault(e["id"][len("nasa_"):], e["artistId"])
    for nasa_id, artist_id in pick.items():
        out = args.stage / "media" / "artist" / artist_id / "profile.webp"
        out.parent.mkdir(parents=True, exist_ok=True)
        _profile(Image.open(args.masters / f"nasa_{nasa_id}" / "original.png")).save(out, "WEBP", quality=92, method=6)

    manifest = json.loads((args.stage / "manifest.json").read_text())
    merged = add_to_manifest(manifest, entries, args.version, library["collection_label"])
    (args.stage / "manifest.json").write_text(json.dumps(merged, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(entries)} NASA photos added; manifest {args.version} written to {args.stage}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
