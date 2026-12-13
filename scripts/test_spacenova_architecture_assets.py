import io
import json
import re
import struct
import tempfile
import unittest
import zipfile
from pathlib import Path

from blender_prepare_architecture import GLTF_OPTIONS, gltf_kwargs, pick_roles
from earth_architecture_assets import (ASSETS, LICENSE, MAX_MODEL_BYTES, ROLES, SOURCE,
                                       SURFACE_TILE_M, classify, image_dimensions,
                                       image_format, manifest_problems, max_map_bytes,
                                       output_name, role_colorspace, role_format)
from inspect_earth_architecture_sources import (archive_contents, extract,
                                                inspect_command, selected)
from prepare_earth_architecture_assets import check, convert, sha256
from setup_earth_architecture_materials import build_module, load

ROOT = Path(__file__).resolve().parents[1]
CLIENT_MATERIALS = ROOT / "apps/spacenova_web/assets/js/game/earth_architecture_materials.mjs"


def fixture_glb(triangles=1800):
    """A minimal valid GLB the shared inspector accepts."""
    doc = {"asset": {"version": "2.0"},
           "accessors": [{"count": triangles * 3}],
           "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}]}
    payload = json.dumps(doc).encode("utf-8")
    payload += b" " * (-len(payload) % 4)
    return struct.pack("<4sIII4s", b"glTF", 2, 20 + len(payload),
                       len(payload), b"JSON") + payload


def png(width=1024, height=1024, filler=b"p"):
    header = b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sII", 13, b"IHDR", width, height)
    return header + b"\x08\x06\x00\x00\x00" + filler * 64


def jpeg(width=1024, height=1024, filler=b"j"):
    # A realistic marker run: SOI, APP0, then SOF0, so the scanner has to skip
    # a segment before it reaches the frame header carrying the dimensions.
    soi = b"\xff\xd8"
    app0 = b"\xff\xe0" + struct.pack(">H", 16) + b"JFIF\x00" + b"\x00" * 9
    sof0 = b"\xff\xc0" + struct.pack(">HBHHB", 17, 8, height, width, 3) + b"\x00" * 9
    return soi + app0 + sof0 + filler * 64


class RoleClassificationTests(unittest.TestCase):
    def test_recognizes_poly_haven_map_suffixes(self):
        self.assertEqual(classify("concrete_pavement_diff_4k.jpg"), "albedo")
        self.assertEqual(classify("asphalt_floor_nor_gl_4k.exr"), "normal")
        self.assertEqual(classify("corrugated_iron_rough_4k.exr"), "roughness")
        self.assertEqual(classify("concrete_pavement_ao_4k.jpg"), "ao")
        self.assertEqual(classify("corrugated_iron_metal_4k.jpg"), "metalness")

    def test_sets_aside_maps_the_client_cannot_use(self):
        for name, role in [("x_nor_dx_4k.png", "normal_directx"),
                           ("x_disp_4k.png", "displacement"),
                           ("x_height_4k.png", "displacement"),
                           ("x_arm_4k.jpg", "arm_packed")]:
            self.assertEqual(classify(name), role)
            self.assertNotIn(role, ROLES, role + " must never be packaged")

    def test_ignores_unrelated_files_and_directories(self):
        self.assertIsNone(classify("license.txt"))
        self.assertIsNone(classify("readme"))
        # A role is read from the filename, never from the folder it sits in.
        self.assertIsNone(classify("rough/notes.txt"))

    def test_only_base_colour_carries_a_colour_transform(self):
        self.assertEqual(role_colorspace("albedo"), "sRGB")
        for role in ("normal", "roughness", "ao", "metalness"):
            self.assertEqual(role_colorspace(role), "Non-Color",
                             role + " must stay linear data")

    def test_every_map_is_written_in_a_bundle_sized_format(self):
        """A float EXR normal saved as PNG became a 16-bit 6 MiB map."""
        for role in ROLES:
            self.assertEqual(role_format(role), "jpeg")
        self.assertEqual(output_name("concrete_pavement", "normal", "1k"),
                         "concrete_pavement-normal-1k.jpeg")


class ImageHeaderTests(unittest.TestCase):
    def test_reads_png_and_jpeg_dimensions_without_an_image_library(self):
        self.assertEqual(image_dimensions(png(1024, 1024)), (1024, 1024))
        self.assertEqual(image_dimensions(jpeg(2048, 2048)), (2048, 2048))
        self.assertEqual(image_format(png()), "png")
        self.assertEqual(image_format(jpeg()), "jpeg")

    def test_a_silent_export_failure_cannot_pass_as_the_requested_size(self):
        self.assertEqual(image_dimensions(jpeg(4096, 4096)), (4096, 4096))
        self.assertNotEqual(image_dimensions(jpeg(4096, 4096)), (1024, 1024))

    def test_rejects_unreadable_or_truncated_maps(self):
        for data in [b"", b"not an image", b"\x89PNG\r\n\x1a\n" + b"\x00" * 4,
                     b"\xff\xd8\xff"]:
            with self.assertRaises(ValueError):
                image_dimensions(data)


def material_record(name, surface, maps=("albedo", "normal", "roughness", "ao")):
    return {
        "kind": "material", "surface": surface, "page": ASSETS[name]["page"],
        "archive": ASSETS[name]["archive"], "archive_sha256": "a" * 64,
        "maps": {role: {"file": output_name(name, role, "1k"), "sha256": "b" * 64,
                        "bytes": 120000, "dimensions": [1024, 1024],
                        "format": role_format(role), "colorspace": role_colorspace(role)}
                 for role in maps},
    }


def good_manifest():
    return {
        "source": SOURCE, "license": LICENSE, "resolution": "1k", "texture_size": 1024,
        "assets": {
            "concrete_pavement": material_record("concrete_pavement", "concrete"),
            "asphalt_floor": material_record("asphalt_floor", "asphalt"),
            "corrugated_iron": material_record("corrugated_iron", "corrugated_iron"),
            "utility_box_01": {
                "kind": "model", "surface": None,
                "page": ASSETS["utility_box_01"]["page"],
                "archive": ASSETS["utility_box_01"]["archive"],
                "archive_sha256": "c" * 64,
                "model": {"file": "utility_box_01.glb", "sha256": "d" * 64,
                          "bytes": 400000, "format": "glb", "triangles": 1800},
            },
        },
    }


class ManifestValidationTests(unittest.TestCase):
    def test_accepts_a_complete_manifest(self):
        self.assertEqual(manifest_problems(good_manifest()), [])

    def test_requires_provenance_and_cc0_licensing(self):
        for key, value in [("license", "MIT"), ("source", "somewhere"), ("license", None)]:
            manifest = good_manifest()
            manifest[key] = value
            self.assertTrue(any(key in p.lower() or "provenance" in p.lower() or
                                "licens" in p.lower() for p in manifest_problems(manifest)))

    def test_requires_a_checksum_for_every_source_archive_and_output(self):
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["archive_sha256"] = "short"
        self.assertIn("asset concrete_pavement has no SHA-256 for its source archive",
                      manifest_problems(manifest))
        manifest = good_manifest()
        del manifest["assets"]["asphalt_floor"]["maps"]["albedo"]["sha256"]
        self.assertIn("asset asphalt_floor map albedo has no SHA-256",
                      manifest_problems(manifest))

    def test_rejects_a_surface_without_its_base_colour(self):
        manifest = good_manifest()
        del manifest["assets"]["concrete_pavement"]["maps"]["albedo"]
        self.assertIn("asset concrete_pavement is missing its albedo map",
                      manifest_problems(manifest))

    def test_rejects_maps_that_are_not_the_requested_resolution(self):
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["maps"]["albedo"]["dimensions"] = [4096, 4096]
        self.assertTrue(any("expected 1024x1024" in p for p in manifest_problems(manifest)))

    def test_rejects_a_colour_transform_on_linear_data(self):
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["maps"]["roughness"]["colorspace"] = "sRGB"
        self.assertTrue(any("Non-Color" in p for p in manifest_problems(manifest)))

    def test_rejects_unsupported_assets_and_roles(self):
        manifest = good_manifest()
        manifest["assets"]["brick_wall_02"] = material_record("concrete_pavement", "concrete")
        self.assertIn("asset brick_wall_02 is not one of the four supported archives",
                      manifest_problems(manifest))
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["maps"]["displacement"] = {
            "sha256": "e" * 64, "bytes": 10, "dimensions": [1024, 1024],
            "format": "png", "colorspace": "Non-Color"}
        self.assertIn("asset concrete_pavement map displacement is not a packaged role",
                      manifest_problems(manifest))

    def test_rejects_an_oversized_map_or_an_implausible_model(self):
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["maps"]["albedo"]["bytes"] = \
            max_map_bytes("1k") + 1
        self.assertTrue(any("allowance for a 1k map" in p for p in manifest_problems(manifest)))
        manifest = good_manifest()
        manifest["assets"]["utility_box_01"]["model"]["triangles"] = 500000
        self.assertTrue(any("triangle count" in p for p in manifest_problems(manifest)))
        manifest = good_manifest()
        manifest["assets"]["utility_box_01"]["model"]["format"] = "fbx"
        self.assertTrue(any("not GLB" in p for p in manifest_problems(manifest)))
        manifest = good_manifest()
        manifest["assets"]["utility_box_01"]["model"]["bytes"] = MAX_MODEL_BYTES + 1
        self.assertTrue(any("site-prop budget" in p for p in manifest_problems(manifest)))

    def test_accepts_the_real_jpeg_output_sizes_and_rejects_16_bit_png_sizes(self):
        """Observed 1K PNG normals were 5.5-6.0 MiB; JPEG lands near 0.5 MiB."""
        manifest = good_manifest()
        for record in manifest["assets"].values():
            for entry in record.get("maps", {}).values():
                entry["bytes"] = 540_000
        self.assertEqual(manifest_problems(manifest), [])
        manifest = good_manifest()
        manifest["assets"]["concrete_pavement"]["maps"]["normal"]["bytes"] = 5_987_477
        self.assertTrue(any("allowance" in p for p in manifest_problems(manifest)))

    def test_the_map_allowance_scales_with_a_deliberate_resolution_change(self):
        self.assertEqual(max_map_bytes("2k"), max_map_bytes("1k") * 4)
        self.assertLess(max_map_bytes("512"), max_map_bytes("1k"))
        manifest = good_manifest()
        manifest["resolution"] = "2k"
        for record in manifest["assets"].values():
            for entry in record.get("maps", {}).values():
                entry["dimensions"] = [2048, 2048]
                entry["bytes"] = 2_000_000
        self.assertEqual(manifest_problems(manifest), [])

    def test_declares_the_wrong_surface(self):
        manifest = good_manifest()
        manifest["assets"]["asphalt_floor"]["surface"] = "concrete"
        self.assertTrue(any("expected 'asphalt'" in p for p in manifest_problems(manifest)))


class ConversionSelectionTests(unittest.TestCase):
    def test_prefers_the_largest_source_for_a_contested_role(self):
        chosen, _ = pick_roles([("small", "x_diff_1k.jpg", 1024),
                                ("large", "x_diff_4k.jpg", 4096)])
        self.assertEqual(chosen["albedo"][0], "large")

    def test_never_converts_directx_normals_or_displacement(self):
        chosen, rejected = pick_roles([("n", "x_nor_dx_4k.png", 4096),
                                       ("d", "x_disp_4k.png", 4096),
                                       ("a", "x_diff_4k.jpg", 4096)])
        self.assertEqual(sorted(chosen), ["albedo"])
        self.assertEqual(sorted(rejected), ["displacement", "normal_directx"])

    def test_model_textures_are_embedded_as_jpeg(self):
        """AUTO kept PNG sources as PNG and produced a 6 MiB utility box."""
        self.assertEqual(GLTF_OPTIONS["export_image_format"], "JPEG")

    def test_export_never_enables_a_decoder_dependent_extension(self):
        self.assertIs(GLTF_OPTIONS["export_draco_mesh_compression_enable"], False)
        self.assertEqual(GLTF_OPTIONS["export_format"], "GLB")
        kwargs = gltf_kwargs(set(GLTF_OPTIONS), "/tmp/box.glb")
        self.assertIs(kwargs["export_draco_mesh_compression_enable"], False)
        self.assertNotIn("export_animations", gltf_kwargs({"export_format"}, "/tmp/box.glb"),
                         "options an older Blender lacks must be dropped")


class BlenderCommandTests(unittest.TestCase):
    """The drivers invoke Blender scripts whose arguments must line up."""

    def test_inspection_passes_the_report_path_as_a_named_argument(self):
        command = inspect_command("blender", Path("s.blend"), Path("/tmp/r.json"))
        # blender_inspect_architecture.py declares --output; a bare positional
        # made argparse exit 2 before any inspection ran.
        self.assertEqual(command[command.index("--output") + 1], "/tmp/r.json")
        self.assertIn("--disable-autoexec", command)
        self.assertIn("--factory-startup", command)
        self.assertIn("--python-exit-code", command)
        self.assertLess(command.index("--"), command.index("--output"))

    def test_conversion_passes_every_argument_the_converter_requires(self):
        command = convert("blender", Path("s.blend"), "utility_box_01", "model",
                          Path("/out"), "1k", 1024, Path("/r.json"), 92, 95)
        self.assertIn("--disable-autoexec", command)
        for flag, value in [("--asset", "utility_box_01"), ("--mode", "model"),
                            ("--output-dir", "/out"), ("--resolution", "1k"),
                            ("--texture-size", "1024"), ("--report", "/r.json"),
                            ("--jpeg-quality", "92"), ("--data-quality", "95")]:
            self.assertEqual(command[command.index(flag) + 1], value, flag)

    def test_both_blender_scripts_accept_what_the_drivers_actually_send(self):
        """Parse each driver's arguments with the Blender script's own parser.

        This is the contract that broke: the inspection driver passed the
        report path positionally while the script required --output, so
        argparse exited 2 before any inspection ran.
        """
        import blender_inspect_architecture as inspector
        import blender_prepare_architecture as converter

        command = inspect_command("blender", Path("s.blend"), Path("/tmp/r.json"))
        tail = command[command.index("--") + 1:]
        self.assertEqual(inspector.build_parser().parse_args(tail).output,
                         Path("/tmp/r.json"))

        for mode, asset in [("material", "concrete_pavement"), ("model", "utility_box_01")]:
            command = convert("blender", Path("s.blend"), asset, mode, Path("/out"),
                              "1k", 1024, Path("/r.json"), 92, 95)
            tail = command[command.index("--") + 1:]
            parsed = converter.build_parser().parse_args(tail)
            self.assertEqual(parsed.asset, asset)
            self.assertEqual(parsed.mode, mode)
            self.assertEqual(parsed.texture_size, 1024)
            self.assertEqual(parsed.resolution, "1k")
            self.assertEqual(parsed.report, Path("/r.json"))
            self.assertEqual(parsed.jpeg_quality, 92)
            self.assertEqual(parsed.data_quality, 95)


class ArchiveHandlingTests(unittest.TestCase):
    def build(self, directory, members):
        path = Path(directory) / "concrete_pavement_4k.blend.zip"
        with zipfile.ZipFile(path, "w") as archive:
            for name in members:
                archive.writestr(name, b"fixture")
        return path

    def test_reports_contents_without_assuming_a_layout(self):
        with tempfile.TemporaryDirectory() as temp:
            path = self.build(temp, ["nested/concrete_pavement_4k.blend",
                                     "textures/concrete_pavement_diff_4k.jpg",
                                     "textures/concrete_pavement_disp_4k.png",
                                     "license.txt"])
            contents = archive_contents(path)
            self.assertEqual(contents["blends"], ["nested/concrete_pavement_4k.blend"])
            self.assertEqual(sorted(contents["textures"]), ["albedo", "displacement"])
            self.assertEqual(contents["unclassified"], ["license.txt"])

    def test_selects_the_shallowest_blend_deterministically(self):
        with tempfile.TemporaryDirectory() as temp:
            path = self.build(temp, ["deep/dir/b.blend", "a.blend",
                                     "textures/concrete_pavement_diff_4k.jpg"])
            with tempfile.TemporaryDirectory() as cache:
                blend, contents = extract(path, Path(cache))
                self.assertEqual(blend.name, "a.blend")
                self.assertEqual(len(contents["blends"]), 2)
                # A second call reuses the SHA-256 addressed extraction.
                again, _ = extract(path, Path(cache))
                self.assertEqual(blend, again)

    def test_refuses_an_archive_with_no_blend_or_an_unsafe_member(self):
        with tempfile.TemporaryDirectory() as temp, tempfile.TemporaryDirectory() as cache:
            path = self.build(temp, ["textures/concrete_pavement_diff_4k.jpg"])
            with self.assertRaisesRegex(ValueError, "No .blend"):
                extract(path, Path(cache))
        with zipfile.ZipFile(io.BytesIO(), "w") as archive:
            archive.writestr("../escape.blend", b"x")
            with self.assertRaisesRegex(ValueError, "Unsafe archive"):
                archive_contents_of(archive)

    def test_restricts_work_to_the_four_supported_archives(self):
        self.assertEqual(sorted(selected([])), sorted(ASSETS))
        self.assertEqual(selected(["utility_box_01"]), ["utility_box_01"])
        with self.assertRaisesRegex(ValueError, "Unsupported asset"):
            selected(["brick_wall_02"])


def archive_contents_of(archive):
    from inspect_earth_tree_sources import safe_members
    return list(safe_members(archive))


class OfflinePackTests(unittest.TestCase):
    """Exercise the real offline check and embedding path on a fixture pack."""

    def write_pack(self, directory):
        output = Path(directory)
        manifest = {"source": SOURCE, "license": LICENSE, "resolution": "1k",
                    "texture_size": 1024, "assets": {}}
        for name, surface in [("concrete_pavement", "concrete"), ("asphalt_floor", "asphalt")]:
            maps = {}
            for role in ("albedo", "normal", "roughness"):
                data = png(filler=role.encode()[:1]) if role_format(role) == "png" \
                    else jpeg(filler=role.encode()[:1])
                path = output / output_name(name, role, "1k")
                path.write_bytes(data)
                maps[role] = {"file": path.name, "sha256": sha256(data), "bytes": len(data),
                              "dimensions": [1024, 1024], "format": image_format(data),
                              "colorspace": role_colorspace(role)}
            manifest["assets"][name] = {
                "kind": "material", "surface": surface, "page": ASSETS[name]["page"],
                "archive": ASSETS[name]["archive"], "archive_sha256": "a" * 64, "maps": maps}
        glb = fixture_glb(triangles=1800)
        (output / "utility_box_01.glb").write_bytes(glb)
        manifest["assets"]["utility_box_01"] = {
            "kind": "model", "surface": None,
            "page": ASSETS["utility_box_01"]["page"],
            "archive": ASSETS["utility_box_01"]["archive"], "archive_sha256": "c" * 64,
            "model": {"file": "utility_box_01.glb", "sha256": sha256(glb),
                      "bytes": len(glb), "format": "glb", "triangles": 1800},
        }
        path = output / "manifest.json"
        path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        return path, output

    def test_verifies_a_prepared_pack_entirely_offline(self):
        with tempfile.TemporaryDirectory() as temp:
            manifest_path, output = self.write_pack(temp)
            self.assertEqual(check(manifest_path, output), 0)

    def test_detects_a_corrupt_or_missing_processed_map(self):
        with tempfile.TemporaryDirectory() as temp:
            manifest_path, output = self.write_pack(temp)
            target = output / output_name("concrete_pavement", "albedo", "1k")
            target.write_bytes(jpeg(filler=b"z"))
            self.assertEqual(check(manifest_path, output), 1)
        with tempfile.TemporaryDirectory() as temp:
            manifest_path, output = self.write_pack(temp)
            (output / output_name("asphalt_floor", "normal", "1k")).unlink()
            self.assertEqual(check(manifest_path, output), 1)

    def test_embeds_only_verified_surfaces_as_offline_data_uris(self):
        with tempfile.TemporaryDirectory() as temp:
            manifest_path, output = self.write_pack(temp)
            manifest, payloads, models = load(manifest_path, output)
            source, total = build_module(manifest, payloads, models)
            self.assertGreater(total, 0)
            self.assertIn("export const EARTH_ARCHITECTURE_DATA = ", source)
            self.assertNotIn("https://dl.polyhaven", source)
            record = json.loads(source.split(" = ", 1)[1])
            self.assertEqual(sorted(record["surfaces"]), ["asphalt", "concrete"])
            # The prepared prop ships alongside the surfaces so the exterior
            # pass can mount it without a second asset path.
            self.assertEqual(sorted(record["models"]), ["utility_box_01"])
            model = record["models"]["utility_box_01"]
            self.assertEqual(model["triangles"], 1800)
            self.assertGreater(len(model["base64"]), 0)
            self.assertNotIn("uri", model)
            self.assertEqual(record["resolution"], "1k")
            self.assertEqual(record["license"], LICENSE)
            for maps in record["surfaces"].values():
                self.assertIn("albedo", maps)
                for entry in maps.values():
                    self.assertTrue(entry["uri"].startswith("data:image/"))

    def test_refuses_to_embed_a_pack_that_does_not_match_its_manifest(self):
        with tempfile.TemporaryDirectory() as temp:
            manifest_path, output = self.write_pack(temp)
            (output / output_name("concrete_pavement", "albedo", "1k")).write_bytes(jpeg(filler=b"q"))
            with self.assertRaisesRegex(ValueError, "Manifest rejected"):
                load(manifest_path, output)


class ClientContractTests(unittest.TestCase):
    def test_tile_sizes_match_the_client_installer(self):
        """The pipeline and the renderer must agree on world texture scale."""
        source = CLIENT_MATERIALS.read_text(encoding="utf-8")
        block = re.search(r"SURFACE_TILE_M = Object\.freeze\(\{(.*?)\}\)", source, re.S)
        self.assertIsNotNone(block, "client SURFACE_TILE_M not found")
        found = {name: float(value) for name, value in
                 re.findall(r"(\w+):\s*([0-9.]+)", block.group(1))}
        self.assertEqual(found, SURFACE_TILE_M)

    def test_every_pipeline_surface_has_a_client_fallback(self):
        source = CLIENT_MATERIALS.read_text(encoding="utf-8")
        block = re.search(r"SURFACE_FALLBACK = Object\.freeze\(\{(.*?)\n\}\)", source, re.S)
        self.assertIsNotNone(block)
        for surface in SURFACE_TILE_M:
            self.assertIn(surface + ":", block.group(1),
                          surface + " has no safe fallback material")


if __name__ == "__main__":
    unittest.main()
