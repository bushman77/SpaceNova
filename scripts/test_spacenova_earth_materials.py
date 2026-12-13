import unittest

from setup_earth_materials import MAPS, select_map


class EarthMaterialMetadataTest(unittest.TestCase):
    def setUp(self):
        self.item = {
            "url": "https://dl.polyhaven.org/file/test.jpg",
            "size": 123,
            "md5": "a" * 32,
        }

    def test_provider_channel_names(self):
        meta = {key: {"1k": {"jpg": self.item}} for key in ("Diffuse", "nor_gl", "Rough")}
        for key in MAPS.values():
            self.assertEqual(select_map(meta, key), (self.item, "jpg"))

    def test_legacy_aliases(self):
        meta = {key: {"1k": {"jpg": self.item}} for key in ("diff", "nor_gl", "rough")}
        for key in MAPS.values():
            self.assertEqual(select_map(meta, key), (self.item, "jpg"))

    def test_missing_channel_reports_available_names(self):
        with self.assertRaisesRegex(ValueError, "Missing 1K Diffuse map; available channels: nor_gl"):
            select_map({"nor_gl": {}}, "Diffuse")

    def test_never_substitutes_directx_normals(self):
        with self.assertRaisesRegex(ValueError, "Missing 1K nor_gl"):
            select_map({"nor_dx": {"1k": {"jpg": self.item}}}, "nor_gl")

    def test_unsafe_url_rejected(self):
        bad = dict(self.item, url="https://example.com/file.jpg")
        with self.assertRaisesRegex(ValueError, "Unexpected Poly Haven asset host"):
            select_map({"Diffuse": {"1k": {"jpg": bad}}}, "Diffuse")


if __name__ == "__main__":
    unittest.main()
