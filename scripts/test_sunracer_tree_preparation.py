import unittest
from array import array
from blender_prepare_tree import corner_uv_pairs, material_budgets
import json
import struct
from setup_earth_tree_models import inspect_glb
from pathlib import Path

from prepare_earth_tree_models import command, SPECIMENS
from prepare_earth_tree_lods import impostor_record, mid_record, MID_LIMIT
from unittest.mock import patch


class TreePreparationTests(unittest.TestCase):
    def test_selects_inspected_lowest_source_lods(self):
        self.assertEqual(SPECIMENS, {"pine": "pine_tree_01_b_LOD2", "fir": "fir_tree_01_c_LOD2"})

    def test_blender_command_disables_autoexec_and_bounds_target(self):
        args = command("blender", Path("source.blend"), SPECIMENS["pine"], Path("out.glb"), 1024)
        self.assertIn("--disable-autoexec", args)
        self.assertIn("--python-exit-code", args)
        self.assertEqual(args[args.index("--object")+1], SPECIMENS["pine"])
        self.assertEqual(args[args.index("--target")+1], "14000")
        self.assertEqual(args[args.index("--texture-size")+1], "1024")


def fixture_glb(required=(), used=(), **extra):
    doc = {"asset": {"version": "2.0"},
           "extensionsRequired": list(required), "extensionsUsed": list(used),
           "accessors": [{"count": 300}],
           "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
           **extra}
    payload = json.dumps(doc).encode("utf-8")
    payload += b" " * (-len(payload) % 4)
    return struct.pack("<4sIII4s", b"glTF", 2, 20+len(payload), len(payload), b"JSON") + payload


class TreeExtensionTests(unittest.TestCase):
    def test_builtin_material_extensions_are_allowed(self):
        extensions = ["KHR_texture_transform", "KHR_materials_specular", "KHR_materials_ior"]
        self.assertEqual(inspect_glb(fixture_glb(extensions, extensions)), 100)

    def test_unknown_required_extension_has_specific_error(self):
        with self.assertRaisesRegex(ValueError, "Unsupported required GLB extensions: EXT_unknown"):
            inspect_glb(fixture_glb(["EXT_unknown"]))

    def test_decoder_extensions_rejected_even_if_optional(self):
        with self.assertRaisesRegex(ValueError, "KHR_draco_mesh_compression"):
            inspect_glb(fixture_glb(used=["KHR_draco_mesh_compression"]))

    def test_animated_tree_rejected(self):
        with self.assertRaisesRegex(ValueError, "skins or animations"):
            inspect_glb(fixture_glb(animations=[{}]))


class TreeUVRecoveryTests(unittest.TestCase):
    def test_preserves_original_uv_pairs_without_clamping_or_reunwrap(self):
        original = array("f", [-0.5, 0.25, 0, 1.5, 0.75, 3, 0.5, 1.25, -2])
        self.assertEqual(corner_uv_pairs(original, 3),
                         array("f", [-0.5, 0.25, 1.5, 0.75, 0.5, 1.25]))
        self.assertEqual(len(original), 9)

    def test_rejects_wrong_corner_count(self):
        with self.assertRaisesRegex(ValueError, "corner"):
            corner_uv_pairs([0, 0, 0], 2)

    def test_rejects_nonfinite_or_degenerate_coordinates(self):
        with self.assertRaisesRegex(ValueError, "non-finite"):
            corner_uv_pairs([0, 0, 0, float("nan"), 1, 0], 2)
        with self.assertRaisesRegex(ValueError, "degenerate"):
            corner_uv_pairs([0, 0, 0, 0, 1, 0], 2)


class TreeImpostorTests(unittest.TestCase):
    def test_command_can_render_impostor_before_middle_decimation(self):
        args = command("blender", Path("source.blend"), SPECIMENS["pine"],
                       Path("mid.glb"), 256, target=1900, impostor=Path("tree.png"))
        self.assertEqual(args[args.index("--target")+1], "1900")
        self.assertEqual(args[args.index("--impostor")+1], "tree.png")

    def test_impostor_header_rejects_non_rgba_or_wrong_size(self):
        for width, color in [(256, 6), (512, 2)]:
            data = b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sIIBBBBBI", 13, b"IHDR",
                       width, 512, 8, color, 0, 0, 0, 0)
            with self.assertRaisesRegex(ValueError, "RGBA impostor"):
                impostor_record(data)


class MiddleBudgetTests(unittest.TestCase):
    def test_observed_pine_collapse_floor_is_accepted(self):
        with patch("prepare_earth_tree_lods.validate_tree", return_value=4986):
            self.assertEqual(mid_record(b"fixture")["triangles"], 4986)

    def test_observed_fir_material_preserving_geometry_is_accepted(self):
        with patch("prepare_earth_tree_lods.validate_tree", return_value=9715):
            self.assertEqual(mid_record(b"fixture")["triangles"], 9715)

    def test_actual_export_remains_bounded(self):
        with patch("prepare_earth_tree_lods.validate_tree", return_value=MID_LIMIT + 1):
            with self.assertRaisesRegex(ValueError, "Mid model budget exceeded"):
                mid_record(b"fixture")


class MaterialBudgetTests(unittest.TestCase):
    def test_crown_gets_most_of_available_budget(self):
        counts = {0: 20000, 1: 8000, 2: 2000, 3: 1000}
        budgets = material_budgets(counts, {1}, 5500)
        self.assertEqual(sum(budgets.values()), 5500)
        self.assertGreaterEqual(budgets[1], 3850)
        self.assertTrue(all(0 < n <= counts[i] for i,n in budgets.items()))

    def test_fractional_crown_minimum_rounds_up(self):
        counts = {0: 20000, 1: 8000, 2: 2000, 3: 1000}
        budgets = material_budgets(counts, {1}, 5501)
        self.assertEqual(sum(budgets.values()), 5501)
        self.assertGreaterEqual(budgets[1], 3851)
        self.assertTrue(all(0 < n <= counts[i] for i,n in budgets.items()))

    def test_small_foliage_is_preserved_without_wasting_budget(self):
        counts = {0: 9000, 1: 200, 2: 10}
        budgets = material_budgets(counts, {1}, 5500)
        self.assertEqual(budgets[1], 200)
        self.assertEqual(budgets[2], 10)
        self.assertEqual(sum(budgets.values()), 5500)

    def test_rejects_missing_foliage(self):
        with self.assertRaisesRegex(ValueError, "foliage"):
            material_budgets({0: 9000}, set(), 5500)


if __name__ == "__main__":
    unittest.main()
