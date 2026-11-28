"""Offline tests for the two staging tools. No network: their fetch functions are replaced.

Run from this folder:
    PYTHONDONTWRITEBYTECODE=1 python3 -m pytest -q -p no:cacheprovider test_staging_tools.py

The fixture is a small multi-artist manifest, turned into the three published wire objects the way the
Kotlin builders do (CatalogBuilder, MediaMapBuilder, SearchBuilder). Each tool must rebuild the manifest
from those objects with nothing lost: every artist, each artist's collection label, and which artist
each wallpaper is credited to.
"""
import copy
import io
import json
import os
import sys
import tempfile
import unittest
from unittest import mock

import reconstruct_staging_manifest as reconstruct
import stage_prod_publish as stage

BASE = "https://media-staging.stillscenes.app"
PROD = "https://media.stillscenes.app"
VERSION = "20261104-01"
WEBP = b"RIFF\x00\x00\x00\x00WEBPVP8 fake"


def source_manifest() -> dict:
    """Three artists, like the NASA catalog: the main one, NASA (own collection), a photographer (singles only)."""
    return {
        "version": VERSION,
        "baseUrl": BASE,
        "artist": {"id": "stillscenes", "label": "StillScenes",
                   "profileImagePath": "media/artist/stillscenes/profile.webp"},
        "folder": {"id": "f~justadded", "title": "Just Added",
                   "profileImagePath": "media/folder/justadded/profile.webp",
                   "featureBannerImagePath": "media/folder/justadded/banner.webp"},
        "wallpapers": [
            {"id": "nasa_iss071e365062", "label": "Acklins Island", "isDark": False, "width": 1440,
             "height": 3120, "downloadRenditionPath": "media/nasa_iss071e365062/download.webp",
             "previewRenditionPath": "media/nasa_iss071e365062/preview.webp",
             "styles": ["photo"], "tags": ["island", "earth"], "colors": ["blue"], "artistId": "nasa"},
            {"id": "nasa_iss072e757530", "label": "Orbital Sunset", "isDark": True, "width": 1440,
             "height": 3120, "downloadRenditionPath": "media/nasa_iss072e757530/download.webp",
             "previewRenditionPath": "media/nasa_iss072e757530/preview.webp",
             "styles": ["amoled", "photo"], "tags": ["sunset"], "colors": ["orange"],
             "artistId": "nasa-don-pettit"},
            {"id": "stillscenes_0e59bd05", "label": "Alpine Dawn", "isDark": False, "width": 1440,
             "height": 3120, "downloadRenditionPath": "media/stillscenes_0e59bd05/download.webp",
             "previewRenditionPath": "media/stillscenes_0e59bd05/preview.webp",
             "styles": ["landscape"], "tags": ["mountain"], "colors": ["pink"]},
        ],
        "artists": [
            {"id": "nasa", "label": "NASA", "profileImagePath": "media/artist/nasa/profile.webp",
             "collectionLabel": "From Orbit"},
            {"id": "nasa-don-pettit", "label": "Don Pettit / NASA",
             "profileImagePath": "media/artist/nasa-don-pettit/profile.webp", "collectionLabel": None},
        ],
    }


def publish(m: dict) -> dict:
    """The published wire objects for manifest `m`, shaped like the Kotlin builders' output."""
    main = m["artist"]
    all_artists = [main] + m.get("artists", [])
    credit = lambda w: w.get("artistId") or main["id"]
    mid = lambda seed: str(stage.media_id(seed))

    wallpapers = [{
        "id": w["id"], "label": w["label"], "collectionLabel": "Singles", "type": "parallax",
        "artistId": credit(w), "dlm": {"w": w["width"], "h": w["height"], "hd": mid(f"{w['id']}:download")},
        "isDark": w["isDark"], "categoryId": f"{credit(w)}~singles", "isSingle": True,
    } for w in m["wallpapers"]]

    categories, artists = [], []
    for a in all_artists:
        own = [w["id"] for w in m["wallpapers"] if credit(w) == a["id"]]
        ids = [f"{a['id']}~singles"]
        categories.append({"id": f"{a['id']}~singles", "label": "Singles", "artistId": a["id"],
                           "categoryType": "Singles", "previewRemixId": own[0], "remixIds": own})
        label = a.get("collectionLabel", "Featured")
        if label is not None:
            ids.append(f"{a['id']}~featured")
            categories.append({"id": f"{a['id']}~featured", "label": label, "artistId": a["id"],
                               "categoryType": "Collection", "previewRemixId": own[0], "remixIds": own})
        artists.append({"id": a["id"], "label": a["label"], "profileImage": {"id": mid(f"{a['id']}:profile")},
                        "slugs": [a["id"]], "categoryIds": ids})

    f = m["folder"]
    content = {"wallpapers": wallpapers, "categories": categories, "artists": artists,
               "folders": [{"id": f["id"], "title": f["title"], "remixIds": [w["id"] for w in m["wallpapers"]]}]}

    data = {}
    for w in m["wallpapers"]:
        data[mid(f"{w['id']}:download")] = {"p~s": f"{BASE}/{w['downloadRenditionPath']}"}
        data[mid(f"{w['id']}:preview")] = {"p~s": f"{BASE}/{w['previewRenditionPath']}"}
    for a in all_artists:
        data[mid(f"{a['id']}:profile")] = {"p~s": f"{BASE}/{a['profileImagePath']}"}
    data[mid(f"{f['id']}:profile")] = {"p~s": f"{BASE}/{f['profileImagePath']}"}
    data[mid(f"{f['id']}:banner")] = {"p~s": f"{BASE}/{f['featureBannerImagePath']}"}

    search = {"remixMetadata": [
        {"remixId": w["id"], **{k: [{"t": t, "r": 1.0} for t in w.get(k, [])] for k in ("styles", "tags", "colors")}}
        for w in m["wallpapers"]]}

    root = f"{BASE}/api/{VERSION}"
    return {f"{root}/content-1a": content, f"{root}/{stage.MEDIA_MAP_KEY}": {"data": data},
            f"{root}/content-metadata-1a": search}


class Reconstruct(unittest.TestCase):
    def run_tool(self, m):
        wire = publish(m)
        with mock.patch.object(reconstruct, "fetch_json", side_effect=lambda url: copy.deepcopy(wire[url])):
            return reconstruct.build(BASE, VERSION)

    def test_multi_artist_catalog_round_trips_unchanged(self):
        expected = source_manifest()
        for w in expected["wallpapers"]:  # this tool never recovers search terms; see its docstring
            for k in ("styles", "tags", "colors"):
                del w[k]
        self.assertEqual(self.run_tool(source_manifest()), expected)

    def test_single_artist_catalog_still_reconstructs_as_before(self):
        m = source_manifest()
        m["wallpapers"] = m["wallpapers"][2:]
        del m["artists"]
        out = self.run_tool(m)
        self.assertNotIn("artists", out)
        self.assertNotIn("artistId", out["wallpapers"][0])
        self.assertNotIn("collectionLabel", out["artist"])


class StageProdPublish(unittest.TestCase):
    def run_tool(self, m):
        wire = publish(m)
        fetched = []

        def fake_fetch(url):
            if url in wire:
                return json.dumps(wire[url]).encode()
            fetched.append(url[len(BASE) + 1:])
            return WEBP

        with tempfile.TemporaryDirectory() as d, mock.patch.object(stage, "fetch", side_effect=fake_fetch), \
                mock.patch.object(sys, "argv", ["stage_prod_publish.py", d, "--version", VERSION]), \
                mock.patch.object(sys, "stderr", io.StringIO()):
            stage.main()
            with open(os.path.join(d, "manifest.json")) as f:
                return json.load(f), fetched

    def test_multi_artist_catalog_round_trips_unchanged(self):
        out, _ = self.run_tool(source_manifest())
        expected = source_manifest()
        expected["baseUrl"] = PROD
        self.assertEqual(out, expected)

    def test_every_artist_profile_image_is_staged(self):
        _, fetched = self.run_tool(source_manifest())
        for a in ("stillscenes", "nasa", "nasa-don-pettit"):
            self.assertIn(f"media/artist/{a}/profile.webp", fetched)
        self.assertEqual(len(fetched), 3 * 2 + 3 + 2)  # 3 wallpapers x 2, 3 artists, folder x 2


if __name__ == "__main__":
    unittest.main()
