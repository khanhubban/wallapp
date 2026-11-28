#!/usr/bin/env python3
"""Find NASA astronaut photos of Earth that could be StillScenes wallpapers.

Searches NASA's Image and Video Library (images-api.nasa.gov, no key needed) for ISS crew
photographs of natural scenes, keeps only those that are usable and big enough, picks
the most detailed phone-shaped slice of each, and writes a page for choosing on a phone.

  python3 nasa_candidates.py --out DIR            # search, filter, build the review page
  python3 nasa_candidates.py --out DIR --max 60   # more candidates

Rules applied (read from the sources on 2026-11-04):
  - NASA: material "not protected by copyright unless noted"; credit the JSC Earth Science
    and Remote Sensing Unit; never imply NASA endorsement. eol.jsc.nasa.gov/FAQ
  - ESA and JAXA astronauts' photos are excluded: both agencies forbid commercial use without
    written permission (esa.int Copyright_Notice_Images; global.jaxa.jp/policy.html). So are
    UAE (MBRSC) and private Axiom crews, who aren't NASA employees.
  - Anything marked as copyrighted is excluded.
  - Station hardware, people and city lights are excluded by description, because the
    collection is meant to be pure nature. The human review catches what text can't.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import urllib.parse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageFilter

from generate import RENDITION_MAX

TARGET_W, TARGET_H = RENDITION_MAX["download"]           # 1440 x 3120
RATIO = TARGET_W / TARGET_H                              # 9 : 19.5
API = "https://images-api.nasa.gov/search"
ASSETS = "https://images-assets.nasa.gov/image"
CREDIT = "Image courtesy of the Earth Science and Remote Sensing Unit, NASA Johnson Space Center"

QUERIES = ["aurora", "milky way", "sunrise", "sunset", "glacier", "desert", "coral reef",
           "volcano", "himalaya", "sahara", "island", "lake", "river delta", "mountains",
           "clouds", "ocean", "bahamas", "snow", "patagonia", "alps"]
# Added 2026-11-27 for the NASA-only catalog (more topics, same filters).
MORE_QUERIES = ["terminator", "airglow", "stars", "moon", "moonrise", "hurricane", "storm",
                "thunderstorm", "cyclone", "sunglint", "atoll", "dunes", "andes", "ice",
                "iceberg", "sea ice", "fjord", "archipelago", "salt flat", "canyon", "plateau",
                "wetlands", "mangrove", "river", "nile", "amazon", "congo", "himalayas",
                "tibetan plateau", "greenland", "antarctica", "iceland", "norway", "alaska",
                "new zealand", "australia", "namib", "gobi", "arabian", "red sea", "persian gulf",
                "mediterranean", "caribbean", "pacific", "atlantic", "indian ocean", "horizon",
                "limb", "twilight", "dawn", "cumulus", "cirrus", "swirl", "plankton bloom",
                "phytoplankton", "crater", "impact crater", "rift valley", "geology", "erosion",
                "farmland", "forest", "tundra", "steppe", "lagoon", "bay", "peninsula", "coast",
                "sahel", "kalahari", "madagascar", "hawaii", "indonesia", "japan", "mexico",
                "chile", "argentina", "canada", "iran", "mongolia", "kazakhstan", "turkey",
                "italy", "baja california", "florida", "california", "namibia", "libya", "chad"]

# Non-NASA agencies whose astronauts' photos need that agency's permission for commercial use.
AGENCY_WORDS = re.compile(
    r"\b(ESA|JAXA|CSA|Roscosmos|European Space Agency|Japan Aerospace|Canadian Space Agency|"
    r"MBRSC|Mohammed bin Rashid|Axiom|cosmonauts?)\b")
# ISS crew from partner agencies (surnames). Matched against photographer/creator fields
# and the description ("taken by ... Gerst").
PARTNER_ASTRONAUTS = [
    # ESA
    "Gerst", "Pesquet", "Cristoforetti", "Parmitano", "Nespoli", "Kuipers", "Peake", "Mogensen",
    "De Winne", "Maurer", "Wandt", "Adenot", "Vittori", "Fuglesang", "Schlegel", "Reiter",
    "Eyharts", "Duque", "Liégeois", "Liegeois",
    # JAXA
    "Wakata", "Noguchi", "Hoshide", "Furukawa", "Yui", "Onishi", "Kanai", "Yamazaki", "Doi",
    "Yonemoto", "Suwa",
    # CSA
    "Hadfield", "Saint-Jacques", "Thirsk", "Payette", "Williams, Dafydd", "Sidey-Gibbons",
    # UAE (MBRSC) and private Axiom crews: not NASA employees, so not NASA's public-domain work
    "Alneyadi", "Al Mansoori", "AlMansoori", "Barnawi", "AlQarni", "Gezeravci", "Gezeravcı",
    # Roscosmos cosmonauts (added 2026-11-27; the 2026-11-27 run found "KUDSVERCHKOV" slipping through)
    "Kud-Sverchkov", "Kudsverchkov", "Kononenko", "Ovchinin", "Skripochka", "Skvortsov", "Borisenko",
    "Ryzhikov", "Dubrov", "Petelin", "Prokopyev", "Kikina", "Mikaev", "Rubtsov", "Chub", "Novitskiy",
    "Shkaplerov", "Artemyev", "Yurchikhin", "Tyurin", "Kotov", "Padalka", "Malenchenko", "Korniyenko",
    "Surayev", "Samokutyaev", "Mashchenko", "Vagner", "Zhukov",
    "Villadei", "Shukla", "Uznanski", "Uznański", "Kapu", "Connor", "Pathy", "Stibbe", "Shoffner",
]
PARTNER_RE = re.compile(r"\b(" + "|".join(re.escape(s) for s in PARTNER_ASTRONAUTS) + r")\b", re.I)
COPYRIGHT_RE = re.compile(r"(©|\(c\)\s*\d{4}|\bcopyright)", re.I)
# In-frame hardware, people, or man-made light: not "pure nature".
CONTENT_RE = re.compile(
    r"\b(solar arrays?|solar panels?|radiators?|truss|soyuz|progress (?:spacecraft|cargo|ms)|"
    r"dragon|cygnus|starliner|htv|canadarm\d?|robotic arm|spacewalks?|spacesuits?|selfie|"
    r"docked|city lights|lights of|portrait|night earth observations?|laboratory|rack|experiment)\b",
    re.I)
# Photos a person looked at and rejected (hardware in frame, cities...), with the reason.
REJECTS_FILE = Path(__file__).with_name("nasa_rejects.json")
ID_RE = re.compile(r"^(iss\d+)([a-z])(\d+)$", re.I)
BURST_FRAMES = 40                                       # frames this close on one roll = one shot


def portrait_size(w: int, h: int) -> tuple[int, int]:
    """Largest 9:19.5 box that fits inside a w x h image."""
    if w / h > RATIO:
        return int(h * RATIO), h
    return w, int(w / RATIO)


def big_enough(w: int | None, h: int | None) -> bool:
    if not (w and h):                                    # some records carry no dimensions
        return False
    return portrait_size(w, h)[1] >= TARGET_H


def _who(m: dict) -> str:
    return " ".join(str(m.get(k) or "") for k in ("photographer", "secondary_creator", "creator"))


def rights_problem(m: dict) -> str | None:
    text = " ".join(str(m.get(k) or "") for k in ("title", "description"))
    if hit := PARTNER_RE.search(_who(m)) or PARTNER_RE.search(text):
        return f"partner-agency astronaut ({hit.group(1)})"
    if hit := AGENCY_WORDS.search(text) or AGENCY_WORDS.search(_who(m)):
        return f"partner agency mentioned ({hit.group(1)})"
    if COPYRIGHT_RE.search(text) or COPYRIGHT_RE.search(_who(m)):
        return "marked as copyrighted"
    return None


def content_problem(m: dict) -> str | None:
    text = " ".join(str(m.get(k) or "") for k in ("title", "description"))
    if hit := CONTENT_RE.search(text):
        return f"not pure nature ({hit.group(1).lower()})"
    return None


def same_burst(a: str, b: str) -> bool:
    ma, mb = ID_RE.match(a), ID_RE.match(b)
    if not (ma and mb):
        return False
    return (ma.group(1).lower(), ma.group(2).lower()) == (mb.group(1).lower(), mb.group(2).lower()) \
        and abs(int(ma.group(3)) - int(mb.group(3))) <= BURST_FRAMES


def best_left(im: Image.Image, crop_w: int) -> int:
    """Left edge of the crop_w-wide window with the most edge detail; centre if it's all flat."""
    gray = im.convert("L")
    edges = gray.filter(ImageFilter.FIND_EDGES)
    w, h = edges.size
    px = edges.load()
    # FIND_EDGES reports false edges along the image border, so skip the outermost pixels.
    cols = [0] + [sum(px[x, y] for y in range(1, h - 1, 2)) for x in range(1, w - 1)] + [0]
    centre = (w - crop_w) // 2
    centre_score = sum(cols[centre:centre + crop_w])
    window = sum(cols[:crop_w])
    best, best_score = 0, window
    for left in range(1, w - crop_w + 1):
        window += cols[left + crop_w - 1] - cols[left - 1]
        if window > best_score:
            best, best_score = left, window
    return best if best_score > centre_score else centre


def credit_line(nasa_id: str) -> str:
    m = ID_RE.match(nasa_id)
    number = f"{m.group(1).upper()}-{m.group(2).upper()}-{int(m.group(3))}" if m else nasa_id
    return f"{CREDIT} ({number})"


# ---- network + page (exercised by the live run, not the unit tests) ----

def _get_json(http, url: str):
    r = http.get(url, timeout=60)
    r.raise_for_status()
    return r.json()


def search(http, query: str, per_query: int, page: int = 1) -> list[dict]:
    qs = urllib.parse.urlencode({"q": query, "media_type": "image", "center": "JSC",
                                 "page_size": per_query, "page": page})
    try:
        items = _get_json(http, f"{API}?{qs}")["collection"]["items"]
    except Exception:                                   # past the last page the API answers 400/404
        return []
    out = []
    for it in items:
        d = it["data"][0]
        if ID_RE.match(d.get("nasa_id", "")):
            out.append({"nasa_id": d["nasa_id"], "title": d.get("title", ""),
                        "description": d.get("description", ""), "date": d.get("date_created", "")[:10],
                        "photographer": d.get("photographer", ""),
                        "secondary_creator": d.get("secondary_creator", ""), "query": query})
    return out


def add_size_and_creator(http, m: dict) -> dict:
    meta = _get_json(http, f"{ASSETS}/{m['nasa_id']}/metadata.json")
    m["width"] = meta.get("File:ImageWidth") or meta.get("EXIF:ExifImageWidth") or 0
    m["height"] = meta.get("File:ImageHeight") or meta.get("EXIF:ExifImageHeight") or 0
    m["creator"] = " ".join(str(meta.get(k) or "") for k in
                            ("AVAIL:Photographer", "AVAIL:Creator", "AVAIL:SecondaryCreator",
                             "EXIF:Artist", "XMP:Creator", "IPTC:By-line")).replace("None", "").strip()
    m["copyright_field"] = str(meta.get("EXIF:Copyright") or meta.get("XMP:Rights") or "")
    m["camera"] = str(meta.get("EXIF:Model") or "")
    return m


def load_rejects(path: Path | None = None) -> dict[str, str]:
    return json.loads((path or REJECTS_FILE).read_text())


def pick(candidates: list[dict], limit: int, exclude: frozenset | set = frozenset()) -> list[dict]:
    """Round-robin across queries so one topic can't fill the page; skip burst duplicates
    and anything a person has already rejected."""
    by_query: dict[str, list[dict]] = {}
    for c in candidates:
        if c["nasa_id"] not in exclude:
            by_query.setdefault(c["query"], []).append(c)
    chosen: list[dict] = []
    while len(chosen) < limit and any(by_query.values()):
        for q in list(by_query):
            while by_query[q]:
                c = by_query[q].pop(0)
                if not any(same_burst(c["nasa_id"], k["nasa_id"]) for k in chosen):
                    chosen.append(c)
                    break
            if len(chosen) >= limit:
                break
    return chosen


def make_tiles(http, out: Path, chosen: list[dict]) -> None:
    (out / "previews").mkdir(parents=True, exist_ok=True)
    (out / "crops").mkdir(parents=True, exist_ok=True)

    def one(i_c):
        i, c = i_c
        c["n"] = f"n{i + 1:02d}"
        large = out / "previews" / f"{c['nasa_id']}.jpg"
        if not large.exists():
            r = http.get(f"{ASSETS}/{c['nasa_id']}/{c['nasa_id']}~large.jpg", timeout=120)
            r.raise_for_status()
            large.write_bytes(r.content)
        im = Image.open(large).convert("RGB")
        cw, ch = portrait_size(*im.size)
        left = best_left(im.resize((im.width // 2, im.height // 2)), crop_w=max(cw // 2, 1)) * 2
        left = min(left, im.width - cw)
        c["crop_left_frac"] = round(left / im.width, 4)       # reused when rendering the original
        im.crop((left, (im.height - ch) // 2, left + cw, (im.height - ch) // 2 + ch)) \
          .save(out / "crops" / f"{c['n']}.jpg", "JPEG", quality=85)
        c["credit"] = credit_line(c["nasa_id"])
        return c

    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(one, enumerate(chosen)))


def build_page(out: Path, chosen: list[dict], stats: dict) -> Path:
    tiles = [{k: c[k] for k in ("n", "nasa_id", "title", "date", "query", "credit")} |
             {"who": c.get("photographer") or c.get("creator") or "", "size": f"{c['width']}x{c['height']}"}
             for c in chosen]
    data = json.dumps({"tiles": tiles, "stats": stats}).replace("</", "<\\/")
    page = out / "index.html"
    page.write_text(PAGE.replace("__DATA__", data))
    (out / "candidates.json").write_text(json.dumps(chosen, indent=2))
    return page


def main(argv=None, http=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--per-query", type=int, default=60)
    ap.add_argument("--max", type=int, default=48)
    ap.add_argument("--pages", type=int, default=1, help="result pages to read per search")
    ap.add_argument("--more", action="store_true", help="also run MORE_QUERIES")
    ap.add_argument("--known", type=Path, nargs="*", default=[],
                    help="candidates.json files from earlier runs; their photos are not shown again")
    args = ap.parse_args(argv)
    if http is None:
        import requests as http
    out = args.out.expanduser()
    out.mkdir(parents=True, exist_ok=True)

    queries = QUERIES + (MORE_QUERIES if args.more else [])
    known = {c["nasa_id"] for f in args.known for c in json.loads(f.expanduser().read_text())}
    found: dict[str, dict] = {}

    def run_query(q: str) -> list[dict]:
        hits: list[dict] = []
        for page in range(1, args.pages + 1):
            got = search(http, q, args.per_query, page)
            hits += got
            if len(got) < 1:
                break
        return hits

    with ThreadPoolExecutor(max_workers=6) as pool:
        for hits in pool.map(run_query, queries):
            for m in hits:
                if m["nasa_id"] not in known:
                    found.setdefault(m["nasa_id"], m)
    print(f"{len(found)} new ISS photos across {len(queries)} searches ({len(known)} already known)", flush=True)

    reasons: dict[str, int] = {}

    def tally(why: str) -> None:
        key = why.split(" (")[0]
        reasons[key] = reasons.get(key, 0) + 1

    first_pass = []
    for m in found.values():
        why = rights_problem(m) or content_problem(m)
        if why:
            tally(why)
        else:
            first_pass.append(m)
    with ThreadPoolExecutor(max_workers=8) as pool:
        sized = list(pool.map(lambda m: add_size_and_creator(http, m), first_pass))
    usable = []
    for m in sized:
        why = (rights_problem(m) or ("marked as copyrighted" if m["copyright_field"].strip() else None)
               or (None if big_enough(m["width"], m["height"]) else "too small for a 1440x3120 slice"))
        if why:
            tally(why)
        else:
            usable.append(m)
    rejects = load_rejects()
    reasons["rejected on sight"] = sum(1 for m in usable if m["nasa_id"] in rejects)
    chosen = pick(usable, args.max, exclude=set(rejects))
    stats = {"searched": len(found), "usable": len(usable), "shown": len(chosen), "rejected": reasons}
    print(f"usable {len(usable)}; showing {len(chosen)}; rejected {reasons}", flush=True)
    make_tiles(http, out, chosen)
    print(f"page: {build_page(out, chosen, stats)}")
    return 0


PAGE = r"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>StillScenes: NASA Earth photos</title>
<style>
:root{color-scheme:dark}
html,body{overflow-x:hidden}
body{margin:0;font:15px/1.45 system-ui,-apple-system,sans-serif;background:#0d0d0d;color:#eee}
header,footer{padding:14px}
h1{font-size:18px;margin:0 0 6px}
.note{color:#aaa;font-size:13px;margin:4px 0}
.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px;padding:0 14px}
.tile{display:flex;flex-direction:column;gap:4px;min-width:0}
.tile img{width:100%;aspect-ratio:9/19.5;object-fit:cover;border-radius:10px;background:#1c1c1c;display:block}
.cap{font-size:11px;color:#999;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
button.keep{font:inherit;font-size:13px;padding:7px;border-radius:8px;border:1px solid #444;background:#1a1a1a;color:#eee}
button.keep.on{background:#245c36;border-color:#4a9;color:#fff}
#picks{font-size:15px;margin-top:8px;word-break:break-word}
</style></head><body>
<header>
<h1>NASA Earth photos: pick your keepers</h1>
<div class="note">Real photos taken by NASA astronauts on the International Space Station, cut to phone shape. Tap a photo to see the whole original frame. Tap Keep on the ones you'd ship.</div>
<div class="note" id="stats"></div>
</header>
<main class="grid" id="grid"></main>
<footer><b>Your keepers</b><div id="picks">none yet</div>
<div class="note">Tell Claude these numbers.</div></footer>
<script>
const DATA = __DATA__;
const KEY = "stillscenes-nasa-keepers";
const keep = new Set(JSON.parse(localStorage.getItem(KEY) || "[]"));
const s = DATA.stats;
document.getElementById("stats").textContent = "Searched " + s.searched + " ISS photos; " + s.usable +
  " passed the rights, content and size checks; showing " + s.shown + ".";
const grid = document.getElementById("grid");
for (const t of DATA.tiles) {
  const d = document.createElement("div");
  d.className = "tile";
  d.innerHTML = '<a target="_blank"><img loading="lazy"></a><div class="cap"></div><div class="cap"></div>' +
    '<button class="keep"></button>';
  d.querySelector("a").href = "previews/" + t.nasa_id + ".jpg";
  d.querySelector("img").src = "crops/" + t.n + ".jpg";
  const caps = d.querySelectorAll(".cap");
  caps[0].textContent = t.n + " · " + t.query + " · " + t.date;
  caps[1].textContent = t.title;
  const b = d.querySelector("button");
  b.dataset.n = t.n;
  b.textContent = "Keep " + t.n;
  grid.appendChild(d);
}
function paint() {
  document.querySelectorAll("button.keep").forEach(b => b.classList.toggle("on", keep.has(b.dataset.n)));
  document.getElementById("picks").textContent = keep.size ? [...keep].sort().join(", ") : "none yet";
}
document.addEventListener("click", e => {
  const b = e.target.closest("button.keep");
  if (!b) return;
  keep.has(b.dataset.n) ? keep.delete(b.dataset.n) : keep.add(b.dataset.n);
  localStorage.setItem(KEY, JSON.stringify([...keep]));
  paint();
});
paint();
</script>
</body></html>
"""

if __name__ == "__main__":
    sys.exit(main())
