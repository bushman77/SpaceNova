import io
import unittest
import zipfile

from inspect_earth_tree_sources import safe_members


class TreeArchiveTests(unittest.TestCase):
    def test_accepts_normal_paths(self):
        with zipfile.ZipFile(io.BytesIO(), "w") as archive:
            archive.writestr("pine.blend", b"test")
            archive.writestr("textures/bark.png", b"test")
            self.assertEqual(len(list(safe_members(archive))), 2)

    def test_rejects_traversal_and_absolute_paths(self):
        for name in ("../tree.blend", "/tree.blend", "C:/tree.blend", "dir\\tree.blend"):
            with zipfile.ZipFile(io.BytesIO(), "w") as archive:
                archive.writestr(name, b"test")
                with self.assertRaisesRegex(ValueError, "Unsafe archive"):
                    list(safe_members(archive))

    def test_rejects_duplicate_casefolded_paths(self):
        with zipfile.ZipFile(io.BytesIO(), "w") as archive:
            archive.writestr("tree.blend", b"test")
            archive.writestr("Tree.blend", b"test")
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                list(safe_members(archive))


if __name__ == "__main__":
    unittest.main()
