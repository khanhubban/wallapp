"""Offline tests for nasa_library.py. No network.

Run from this folder:  python3 -m unittest test_nasa_library -v
"""
import unittest

from PIL import Image

import nasa_library as lib


def rec(**kw):
    base = {"nasa_id": "iss071e365062", "title": "Acklins Island", "description": "", "photographer": ""}
    base.update(kw)
    return base


class Photographer(unittest.TestCase):
    def test_metadata_field_wins(self):
        self.assertEqual(lib.photographer_of(rec(photographer="Terry Virts")), "Terry Virts")

    def test_named_in_the_description(self):
        # Real wording from the 2026-11-04 set.
        self.assertEqual(lib.photographer_of(rec(description=
            "Acklins, an island in the Bahamas, was photographed by NASA astronaut Mike Barratt as the "
            "International Space Station orbited 256 miles above.")), "Mike Barratt")
        self.assertEqual(lib.photographer_of(rec(description=
            "Wadis in Yemen were pictured by NASA astronaut and Expedition 69 Flight Engineer Woody Hoburg "
            "as the station orbited.")), "Woody Hoburg")
        self.assertEqual(lib.photographer_of(rec(description=
            "NASA astronaut Scott Kelly of Expedition 44 aboard the International Space Station on July 30, "
            "2015 captured this sunrise.")), "Scott Kelly")
        self.assertEqual(lib.photographer_of(rec(description=
            "The station was orbiting 261 miles above. Credit: NASA/Chris Williams")), "Chris Williams")

    def test_an_astronaut_who_is_only_the_subject_is_not_the_photographer(self):
        self.assertIsNone(lib.photographer_of(rec(description=
            "NASA astronaut Tracy Caldwell Dyson works inside the station.")))

    def test_nobody_named(self):
        self.assertIsNone(lib.photographer_of(rec(description="The Bahamas from orbit.")))


class Credit(unittest.TestCase):
    def test_unnamed_photos_are_credited_to_nasa(self):
        self.assertEqual(lib.credit_for(None), ("nasa", "NASA"))

    def test_named_photos_carry_the_photographer_and_nasa(self):
        self.assertEqual(lib.credit_for("Terry Virts"), ("nasa-terry-virts", "Terry Virts / NASA"))
        self.assertEqual(lib.credit_for("Don Pettit"), ("nasa-don-pettit", "Don Pettit / NASA"))


class Master(unittest.TestCase):
    def test_master_is_exactly_download_size(self):
        out = lib.render_master(Image.new("RGB", (8256, 5504)), 0.4)
        self.assertEqual(out.size, (1440, 3120))

    def test_crop_lands_where_the_picker_showed_it(self):
        # Left half black, right half white: a crop starting at 0.6 of the width is all white.
        im = Image.new("RGB", (6000, 4000), "black")
        im.paste((255, 255, 255), (3000, 0, 6000, 4000))
        out = lib.render_master(im, 0.6)
        self.assertEqual(out.getpixel((10, 1560)), (255, 255, 255))
        self.assertEqual(lib.render_master(im, 0.0).getpixel((10, 1560)), (0, 0, 0))

    def test_crop_never_runs_off_the_right_edge(self):
        im = Image.new("RGB", (6000, 4000), "black")
        im.paste((255, 255, 255), (5990, 0, 6000, 4000))        # thin white strip at the far right
        out = lib.render_master(im, 0.99)
        self.assertEqual(out.size, (1440, 3120))
        self.assertGreater(out.getpixel((1439, 1560))[0], 200)  # the strip is still inside the crop

    def test_dark_detection(self):
        self.assertTrue(lib.is_dark(Image.new("RGB", (100, 100), (10, 20, 15))))
        self.assertFalse(lib.is_dark(Image.new("RGB", (100, 100), (120, 160, 200))))


class Manifest(unittest.TestCase):
    def base(self):
        return {"version": "20260709-06", "baseUrl": "https://media-staging.stillscenes.app",
                "artist": {"id": "stillscenes", "label": "StillScenes", "profileImagePath": "media/artist/stillscenes/profile.webp"},
                "folder": {"id": "f~justadded", "title": "Just Added", "profileImagePath": "p", "featureBannerImagePath": "b"},
                "wallpapers": [{"id": "stillscenes_0e59bd05", "label": "Alpine Dawn"}]}

    def entries(self):
        return [lib.wallpaper_entry("iss071e365062", "Acklins Island, Bahamas", "island", lib.credit_for(None), False),
                lib.wallpaper_entry("iss072e757530", "Orbital Sunset", "sunset", lib.credit_for("Don Pettit"), True)]

    def test_new_photos_come_first_and_old_ones_stay(self):
        m = lib.add_to_manifest(self.base(), self.entries(), "20261104-01", "From Orbit")
        self.assertEqual([w["id"] for w in m["wallpapers"]],
                         ["nasa_iss071e365062", "nasa_iss072e757530", "stillscenes_0e59bd05"])
        self.assertEqual(m["version"], "20261104-01")

    def test_one_artist_per_credit_with_the_collection_on_nasa_only(self):
        m = lib.add_to_manifest(self.base(), self.entries(), "20261104-01", "From Orbit")
        arts = {a["id"]: a for a in m["artists"]}
        self.assertEqual(set(arts), {"nasa", "nasa-don-pettit"})
        self.assertEqual(arts["nasa"]["collectionLabel"], "From Orbit")
        self.assertIsNone(arts["nasa-don-pettit"]["collectionLabel"])
        self.assertEqual(arts["nasa-don-pettit"]["label"], "Don Pettit / NASA")
        self.assertEqual(arts["nasa"]["profileImagePath"], "media/artist/nasa/profile.webp")

    def test_wallpaper_entry_shape(self):
        w = self.entries()[1]
        self.assertEqual(w["artistId"], "nasa-don-pettit")
        self.assertEqual(w["credit"], "Don Pettit / NASA")
        self.assertEqual((w["width"], w["height"]), (1440, 3120))
        self.assertEqual(w["downloadRenditionPath"], "media/nasa_iss072e757530/download.webp")
        self.assertTrue(w["isDark"])
        self.assertIn("amoled", w["styles"])
        self.assertIn("sunset", w["tags"])
        self.assertIn("earth", w["tags"])

    def test_a_second_batch_does_not_repeat_artists_already_in_the_manifest(self):
        # The first batch, as re-staged from the published catalog, already lists nasa and Don Pettit.
        first = lib.add_to_manifest(self.base(), self.entries(), "20261104-01", "From Orbit")
        second = [lib.wallpaper_entry("iss073e000001", "Night Lights", "city", lib.credit_for(None), True),
                  lib.wallpaper_entry("iss073e000002", "Nile Delta", "river", lib.credit_for("Don Pettit"), False),
                  lib.wallpaper_entry("iss073e000003", "Gulf Stream", "ocean", lib.credit_for("Jasmin Moghbeli"), False)]
        m = lib.add_to_manifest(first, second, "20261127-01", "From Orbit")
        self.assertEqual([a["id"] for a in m["artists"]], ["nasa", "nasa-don-pettit", "nasa-jasmin-moghbeli"])
        self.assertEqual(m["artists"][:2], first["artists"])  # the existing entries are kept as they were

    def test_adding_the_same_photo_twice_is_refused(self):
        once = lib.add_to_manifest(self.base(), self.entries(), "20261104-01", "From Orbit")
        with self.assertRaises(ValueError):
            lib.add_to_manifest(once, self.entries(), "20261104-02", "From Orbit")

    def test_a_reviewed_crop_overrides_the_pickers(self):
        self.assertEqual(lib.crop_for({"nasa_id": "x", "crop_left_frac": 0.42}, {"crop_left_frac": 0.69}), 0.42)
        self.assertEqual(lib.crop_for({"nasa_id": "x"}, {"crop_left_frac": 0.69}), 0.69)

    def test_a_label_naming_nasa_officially_is_refused(self):
        # NASA's media rules: never imply endorsement ("official", "NASA collection").
        with self.assertRaises(ValueError):
            lib.add_to_manifest(self.base(), self.entries(), "20261104-01", "Official NASA Collection")


if __name__ == "__main__":
    unittest.main()
