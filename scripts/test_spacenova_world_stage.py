"""Exercise world asset preflight without contacting a server."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("stage_world", Path(__file__).with_name("stage-compiled-world.py"))
world = importlib.util.module_from_spec(spec)
spec.loader.exec_module(world)

def fixture(root):
    directory = root / world.REL
    directory.mkdir(parents=True)
    archive = b"fixture archive"
    digest = hashlib.sha256(archive).hexdigest()
    collision = b"SNC1" + bytes(24) + bytes.fromhex(digest)
    (directory / "continental_gateway.eqg").write_bytes(archive)
    (directory / "collision.bin").write_bytes(collision)
    tree_profile = dict(schema="spacenova.collision_profile.v1",
                        collision=dict(format="SNC1"), tree_count=1)
    (directory / "collision-trees-v1.json").write_text(json.dumps(tree_profile))
    (directory / "collision-trees-v1.bin").write_bytes(b"tree-collision-data")
    (directory / "resource-habitats-v1.json").write_text(json.dumps({"habitats": []}))
    manifest = dict(schema="spacenova.zone_candidate.v1", status="candidate",
                    system="sol", body="earth", zone="continental_gateway",
                    revision="0001", region_id="sol:surface:earth:arrival_site",
                    coordinates="east_up_south_metres")
    manifest["archive"] = dict(file="continental_gateway.eqg", bytes=len(archive), sha256=digest)
    manifest["collision"] = dict(file="collision.bin", bytes=len(collision),
                                 sha256=hashlib.sha256(collision).hexdigest(), format="SNC1")
    (directory / "manifest.json").write_text(json.dumps(manifest))
    return directory, manifest

class WorldStageTest(unittest.TestCase):
    def test_valid_candidate_copies_only_the_three_verified_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory, manifest = fixture(root / "source")
            (directory / "private-source.blend").write_text("not for deployment")
            self.assertEqual(world.stage(root / "source", root / "staged"), manifest["archive"]["sha256"])
            self.assertEqual(set(p.name for p in (root / "staged" / world.REL).iterdir()),
                             {"manifest.json", "collision.bin", "continental_gateway.eqg",
                              "collision-trees-v1.json", "collision-trees-v1.bin",
                              "resource-habitats-v1.json"})

    def test_corruption_and_wrong_collision_identity_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory, manifest = fixture(root)
            (directory / "continental_gateway.eqg").write_bytes(b"corrupt")
            with self.assertRaises(ValueError):
                world.validate(root)
            (directory / "continental_gateway.eqg").write_bytes(b"fixture archive")
            collision = b"SNC1" + bytes(56)
            (directory / "collision.bin").write_bytes(collision)
            manifest["collision"]["sha256"] = hashlib.sha256(collision).hexdigest()
            (directory / "manifest.json").write_text(json.dumps(manifest))
            with self.assertRaisesRegex(ValueError, "not bound"):
                world.validate(root)

    def test_symlink_archive_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory, _ = fixture(root)
            path = directory / "continental_gateway.eqg"
            saved = directory / "original.eqg"
            path.rename(saved)
            path.symlink_to(saved)
            with self.assertRaises(ValueError):
                world.validate(root)

if __name__ == "__main__":
    unittest.main()
