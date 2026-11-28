"""Offline tests for nasa_candidates.py. No network.

Run from this folder:  python3 -m unittest test_nasa_candidates -v
"""
import unittest

from PIL import Image, ImageDraw

import nasa_candidates as n


def meta(**kw):
    base = {"nasa_id": "iss058e005282", "title": "Aurora over Canada", "description": "An aurora glows.",
            "photographer": "", "width": 5568, "height": 3712}
    base.update(kw)
    return base


class PortraitCrop(unittest.TestCase):
    def test_landscape_d5_frame_gives_full_height_slice(self):
        cw, ch = n.portrait_size(5568, 3712)
        self.assertEqual(ch, 3712)
        self.assertAlmostEqual(cw / ch, 9 / 19.5, places=2)

    def test_needs_a_slice_at_least_download_tall(self):
        self.assertTrue(n.big_enough(5568, 3712))                # D5: 3712 tall slice
        self.assertFalse(n.big_enough(4288, 2848))                # D2Xs: 2848 < 3120
        self.assertFalse(n.big_enough(1440, 2000))                # portrait but short

    def test_missing_size_counts_as_not_big_enough(self):
        # Some NASA records have no dimensions in metadata.json; the live run hit this.
        self.assertFalse(n.big_enough(0, 0))
        self.assertFalse(n.big_enough(5568, 0))
        self.assertFalse(n.big_enough(None, None))

    def test_portrait_source_is_limited_by_its_width(self):
        cw, ch = n.portrait_size(2000, 6000)
        self.assertEqual(cw, 2000)
        self.assertLessEqual(ch, 6000)


class Rights(unittest.TestCase):
    def test_nasa_or_unnamed_photographer_is_fine(self):
        self.assertIsNone(n.rights_problem(meta()))
        self.assertIsNone(n.rights_problem(meta(photographer="Don Pettit")))

    def test_partner_agency_astronaut_is_rejected(self):
        # ESA and JAXA forbid commercial use without written permission.
        self.assertIn("Gerst", n.rights_problem(meta(photographer="Alex Gerst")))
        self.assertIsNotNone(n.rights_problem(meta(description="Photo by JAXA astronaut Koichi Wakata.")))
        self.assertIsNotNone(n.rights_problem(meta(description="Taken by ESA astronaut Thomas Pesquet.")))

    def test_uae_and_private_astronauts_are_rejected(self):
        # NASA lists these crews' photos too, but they aren't NASA employees, so NASA's
        # "not copyrighted" rule doesn't cover their work. Found on n20 (Swiss Alps), 2026-11-04.
        self.assertIn("Alneyadi", n.rights_problem(meta(photographer="Sultan Alneyadi")))
        self.assertIsNotNone(n.rights_problem(meta(photographer="Hazza Al Mansoori")))
        self.assertIsNotNone(n.rights_problem(meta(description="Taken by Axiom Mission 2 crew.")))
        self.assertIsNotNone(n.rights_problem(meta(description="Photo by MBRSC astronaut.")))

    def test_roscosmos_cosmonauts_are_rejected(self):
        # "KUDSVERCHKOV" came back as a photographer in the 2026-11-27 run and wasn't caught.
        self.assertIsNotNone(n.rights_problem(meta(photographer="KUDSVERCHKOV")))
        self.assertIsNotNone(n.rights_problem(meta(photographer="Sergey Ryzhikov")))
        self.assertIsNotNone(n.rights_problem(meta(description="Taken by a cosmonaut on the station.")))

    def test_agency_words_match_whole_words_only(self):
        # "mesa" contains "esa"; a mesa in Arizona is not the European Space Agency.
        self.assertIsNone(n.rights_problem(meta(description="A sandstone mesa in Arizona.")))

    def test_copyright_marks_are_rejected(self):
        self.assertIsNotNone(n.rights_problem(meta(description="(c) 2020 Some Photographer")))
        self.assertIsNotNone(n.rights_problem(meta(description="Copyright protected image.")))


class Content(unittest.TestCase):
    def test_station_hardware_and_people_are_rejected(self):
        self.assertIsNotNone(n.content_problem(meta(description="Solar arrays frame the aurora.")))
        self.assertIsNotNone(n.content_problem(meta(title="Spacewalk over the Pacific")))
        self.assertIsNotNone(n.content_problem(meta(description="The Soyuz spacecraft is docked.")))
        self.assertIsNotNone(n.content_problem(meta(description="City lights of Cairo at night.")))

    def test_lab_work_and_night_shots_are_rejected(self):
        # Both slipped through the first live run (2026-11-04): a "glacier" search returned the
        # GLACIER lab freezer, and a night shot of the Nile delta is city lights.
        self.assertIsNotNone(n.content_problem(meta(
            title="GLACIER Express Rack Setup",
            description="NASA astronaut Tracy Caldwell Dyson works in the Destiny laboratory.")))
        self.assertIsNotNone(n.content_problem(meta(
            title="Earth Observations",
            description="Night Earth Observations taken by Expedition 63 crew. Nile River delta.")))

    def test_plain_earth_photo_passes(self):
        self.assertIsNone(n.content_problem(meta(
            description="Earth observation taken by an Expedition 58 crew member: aurora over Canada.")))


class Duplicates(unittest.TestCase):
    def test_burst_frames_from_the_same_roll_count_as_one(self):
        self.assertTrue(n.same_burst("iss058e005282", "iss058e005290"))
        self.assertFalse(n.same_burst("iss058e005282", "iss058e005900"))   # far apart
        self.assertFalse(n.same_burst("iss058e005282", "iss059e005282"))   # other mission

    def test_unparseable_ids_are_never_duplicates(self):
        self.assertFalse(n.same_burst("0300803", "0300804"))


class Pick(unittest.TestCase):
    def cand(self, nasa_id, query):
        return {"nasa_id": nasa_id, "query": query}

    def test_round_robin_skips_bursts_and_human_rejects(self):
        cands = [self.cand("iss058e000100", "aurora"), self.cand("iss058e000105", "aurora"),
                 self.cand("iss060e000001", "aurora"), self.cand("iss061e000001", "desert"),
                 self.cand("iss062e000001", "desert")]
        got = [c["nasa_id"] for c in n.pick(cands, 10, exclude={"iss062e000001"})]
        self.assertEqual(got, ["iss058e000100", "iss061e000001", "iss060e000001"])

    def test_reject_file_has_a_reason_for_every_id(self):
        rejects = n.load_rejects()
        self.assertTrue(rejects)
        for nasa_id, why in rejects.items():
            self.assertRegex(nasa_id, r"^iss\d+e\d+$")
            self.assertTrue(why.strip())


class Window(unittest.TestCase):
    def test_picks_the_slice_with_the_most_detail(self):
        im = Image.new("L", (600, 200), 40)
        d = ImageDraw.Draw(im)
        for x in range(470, 600, 6):                                # stripes on the right only
            d.line([(x, 0), (x, 199)], fill=230, width=2)
        left = n.best_left(im, crop_w=100)
        self.assertGreaterEqual(left, 450)
        self.assertLessEqual(left + 100, 600)

    def test_flat_image_keeps_the_centre(self):
        im = Image.new("L", (600, 200), 40)
        self.assertEqual(n.best_left(im, crop_w=100), 250)


class Credit(unittest.TestCase):
    def test_credit_line_names_jsc_and_the_photo_number(self):
        line = n.credit_line("iss058e005282")
        self.assertIn("Earth Science and Remote Sensing Unit, NASA Johnson Space Center", line)
        self.assertIn("ISS058-E-5282", line)


if __name__ == "__main__":
    unittest.main()
