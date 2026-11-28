# content_pipeline generate script

Operator-run Python helper for the StillScenes content pipeline: generate candidate
images (BFL FLUX 3 Image Klein, already at full download size), curate them into
`masters/`, render the shipped WebP renditions, and emit the `manifest.json` that
the Kotlin `:service:content-pipeline` module builds, validates, and publishes.

**Model choice:** FLUX 3 Image Klein was picked on 2026-11-04 by a blind
side-by-side against FLUX.2 [klein] 4B (`bakeoff.py`, 10 scenic + minimal prompts).
To compare models again, see the docstring at the top of `bakeoff.py`.

This directory is plain Python (no Gradle). The only non-stdlib deps are
`pillow` and `requests`, both already available in this environment.

## Workflow

### 0. Requirements

- `BFL_API_KEY` — API key for the BFL image generation API. **Never commit
  this.** `generate_candidates` takes it from the environment if set, otherwise
  from a `BFL_API_KEY=...` line in `~/.config/stillscenes/keys.env` (keep that
  file `chmod 600`). It raises before making any request if neither has it.
  `requests` is imported inside that function only, so importing `generate` or
  running the test suite never touches the network and never needs the key.
- An `rclone` remote configured for the Cloudflare R2 account that hosts the
  `stillscenes-masters` bucket (the Kotlin publisher already uses a remote
  named `r2staging` for the renditions bucket — reuse the same remote here
  unless you've set up a separate one for masters).

### 1. Generate candidates

```python
from generate import generate_candidates
generate_candidates(["prompt describing scene..."], out_dir="candidates/")
```

Calls BFL's FLUX 3 Image Klein (`api.bfl.ai/v1/flux-3-image-klein`) once per
prompt at **1440×3120**, the download rendition size, so nothing is upscaled.
That size bills at BFL's `4k` tier (about $0.036 per image). Each image waits up
to 5 minutes; most take 10–65 s.

For every prompt it writes `candidates/cand_<i>.png` plus `cand_<i>.json`
(prompt, seed, model, cost in BFL credits, where 1 credit = $0.01), so any
master can be traced back to exactly what produced it. A moderated prompt is
skipped with a message; a bad key or empty balance stops the batch at once.

### 2. Curate

Manually review `candidates/*.png` and pick winners. Copy each chosen image and
its `.json` to `masters/<wallpaper-id>/original.png` / `original.json` (the
master archive — keep the full-resolution source in case you need to re-render
later).

### 3. OLED dark-gradient eyeball check

StillScenes wallpapers are viewed full-screen on phone displays, many of them
OLED/AMOLED with true blacks. WebP at q92 can introduce visible banding in
dark gradients that isn't obvious at thumbnail size. Before rendering:

- View `masters/<id>/original.png` at 100% zoom on an OLED/AMOLED screen if
  you have one (or a display capable of true blacks).
- Focus on the darkest gradient regions (sky-to-horizon fades, shadow
  falloffs) and look for visible banding/posterization steps rather than a
  smooth gradient.
- If banding is visible, regenerate or re-grade the source before it goes
  into a rendition — `render_webp` uses `method=6` to minimize (not
  eliminate) banding, so a master with existing banding will still show it.

### 4. Render renditions + build the manifest

```python
from generate import build_manifest, render_webp, RENDITION_MAX

wallpapers = [
    {
        "id": "stillscenes_1a2b3c4d",
        "label": "Aurora 01",
        "is_dark": True,
        "width": 1440,
        "height": 3120,
        "tags": ["dark"],
        "styles": ["amoled"],
        "colors": ["dark"],
    },
    # ...one entry per curated wallpaper
]

out_dir = "dist/20260709-01"  # manifest.json lives here; media/ is a sibling

for w in wallpapers:
    src = f"masters/{w['id']}/original.png"
    render_webp(src, f"{out_dir}/media/{w['id']}/download.webp", *RENDITION_MAX["download"])
    render_webp(src, f"{out_dir}/media/{w['id']}/preview.webp", *RENDITION_MAX["preview"])

# Also render artist/folder profile + banner images to:
#   {out_dir}/media/artist/stillscenes/profile.webp
#   {out_dir}/media/folder/justadded/profile.webp
#   {out_dir}/media/folder/justadded/banner.webp

manifest = build_manifest("20260709-01", "https://media-staging.stillscenes.app", wallpapers)

import json
with open(f"{out_dir}/manifest.json", "w") as f:
    json.dump(manifest, f, indent=2)
```

**Layout matters:** the Kotlin publisher (`Main.kt`) resolves every rendition
path in the manifest (`downloadRenditionPath`, `previewRenditionPath`,
`profileImagePath`, `featureBannerImagePath`) relative to the directory that
contains `manifest.json`. Keep `media/` as a sibling of `manifest.json`, exactly
as built above, or the publish step will fail to find the files.

### 5. Upload masters/ to the archive bucket

Archive the full-resolution masters (pre-render, with their `.json` provenance) to the
`stillscenes-masters` R2 bucket so they can be re-processed later without
re-running generation:

```bash
rclone copy masters/ r2staging:stillscenes-masters/$(date +%Y%m%d)/ --progress
```

(Swap `r2staging` for your local remote name if it differs — see Requirements
above.)

### 6. Run the Kotlin build → validate → publish pipeline

```bash
./gradlew :service:content-pipeline:run --args="dist/20260709-01/manifest.json"
```

This builds the catalog/search/media wire bundle from the manifest, validates
referential integrity, publishes to the CDN-backed staging bucket with a
read-back check, and prints the version to flip the RC `catalog_version` to
once you're satisfied it's live.

## NASA astronaut photos (real photographs, added 2026-11-04)

Real Earth photos taken from the International Space Station, from NASA's Image and Video
Library (no key needed). NASA material is not copyrighted unless noted; NASA must be credited
and must never appear to endorse the app.

1. **Find candidates:** `python3 nasa_candidates.py --out ../../../stillscenes-nasa-<date>`
   searches 20 nature topics and drops the following: photos by ESA, JAXA, CSA, UAE and Axiom
   crews (those aren't NASA's to give away); anything marked copyrighted; descriptions naming
   hardware, people or city lights; frames too small for 1440×3120; and IDs in
   `nasa_rejects.json` (each one rejected on sight, with a reason). It builds a phone page for
   picking.
2. **Look at every crop.** Text filters miss things, e.g. a capsule at the frame's edge. Add each
   bad photo to `nasa_rejects.json` with the reason.
3. **List what ships** in `nasa_library.json`, with a human name for each photo.
4. **Build:** stage the current catalog with
   `service/content-pipeline/tools/stage_prod_publish.py <stage> --target-base <same host>`, then
   `python3 nasa_library.py --picker <picker dir> --stage <stage> --masters <dir> --version <v>`.
   That downloads each `~orig.jpg` and renders a 1440×3120 master plus `.json` provenance. It
   writes the renditions and adds the photos to `<stage>/manifest.json`.

**Credit:** a photo is credited "NASA". When NASA names the photographer (in the metadata, or
a caption line like "Credit: NASA/Chris Williams"), the credit is "Chris Williams / NASA".
Every credit is its own artist, so the app shows it under the wallpaper with no UI change.
The NASA insignia is never used, so artist pictures are crops of the photos. Collection names
must not contain "official" or "NASA"; `add_to_manifest` refuses those.

## Testing

Everything is unit tested with stdlib `unittest` (no pytest in this
environment), including `generate_candidates`, against a fake BFL API: no test
touches the network or needs a key.

```bash
cd script/content_pipeline && python3 -m unittest test_generate test_bakeoff test_nasa_candidates test_nasa_library -v
```
