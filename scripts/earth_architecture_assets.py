#!/usr/bin/env python3
"""Provenance tables and manifest rules for the Earth architectural asset pack.

Pure data and validation helpers shared by the inspect, prepare and setup
drivers. Importing this module must never require Blender, a network or the
owner's source archives, so the offline --check path and the regression tests
can both rely on it.
"""
from pathlib import Path

LICENSE = "CC0-1.0"
LICENSE_URL = "https://polyhaven.com/license"
SOURCE = "Poly Haven / CC0"

# Only these four archives belong to this initiative. Nothing else in the
# source directory is ever read, extracted, modified or removed.
ASSETS = {
    "concrete_pavement": {
        "archive": "concrete_pavement_4k.blend.zip",
        "kind": "material",
        "surface": "concrete",
        "page": "https://polyhaven.com/a/concrete_pavement",
    },
    "asphalt_floor": {
        "archive": "asphalt_floor_4k.blend.zip",
        "kind": "material",
        "surface": "asphalt",
        "page": "https://polyhaven.com/a/asphalt_floor",
    },
    "corrugated_iron": {
        "archive": "corrugated_iron_4k.blend.zip",
        "kind": "material",
        "surface": "corrugated_iron",
        "page": "https://polyhaven.com/a/corrugated_iron",
    },
    "utility_box_01": {
        "archive": "utility_box_01_4k.blend.zip",
        "kind": "model",
        "surface": None,
        "page": "https://polyhaven.com/a/utility_box_01",
    },
}

# Surfaces the client installer knows about, with the world size of one
# texture repeat. Keep in step with SURFACE_TILE_M in
# apps/spacenova_web/assets/js/game/earth_architecture_materials.mjs.
SURFACE_TILE_M = {"concrete": 4.0, "asphalt": 6.0, "corrugated_iron": 2.5}

# Maps the client can consume. Base colour is mandatory; the rest are optional
# so a partial source archive still yields a usable surface.
ROLES = ("albedo", "normal", "roughness", "ao", "metalness")
REQUIRED_ROLES = ("albedo",)
# Displacement is deliberately never packaged: the pad and walls are flat
# geometry and parallax or tessellation is out of scope for this pass.
IGNORED_ROLES = ("displacement",)

RESOLUTIONS = {"512": 512, "1k": 1024, "2k": 2048}
DEFAULT_RESOLUTION = "1k"

# Longest tokens first so "nor_gl" is never matched by a looser "nor" rule.
ROLE_TOKENS = (
    ("nor_gl", "normal"),
    ("normal_gl", "normal"),
    ("nor_dx", "normal_directx"),
    ("normal_dx", "normal_directx"),
    ("roughness", "roughness"),
    ("rough", "roughness"),
    ("metalness", "metalness"),
    ("metallic", "metalness"),
    ("metal", "metalness"),
    ("spec", "metalness"),
    ("diffuse", "albedo"),
    ("albedo", "albedo"),
    ("diff", "albedo"),
    ("color", "albedo"),
    ("_col", "albedo"),
    ("basecolor", "albedo"),
    ("displacement", "displacement"),
    ("height", "displacement"),
    ("disp", "displacement"),
    ("arm", "arm_packed"),
    ("ao", "ao"),
)

# Budgets for the embedded client payload. The pack is base64 encoded into the
# JS bundle, which every client already loads offline, so a map that looks
# merely large on disk costs a third again in the bundle and the same in VRAM.
# The per-map allowance scales with area so a deliberate 2K run is not
# rejected as implausible, while MAX_PACK_BYTES stays the real budget guard.
MAX_MAP_BYTES_1K = 3 * 1024 * 1024
MAX_PACK_BYTES = 24 * 1024 * 1024
MAX_MODEL_BYTES = 3 * 1024 * 1024
MAX_MODEL_TRIANGLES = 6000


def max_map_bytes(resolution):
    side = RESOLUTIONS.get(resolution, RESOLUTIONS[DEFAULT_RESOLUTION])
    return int(MAX_MAP_BYTES_1K * (side / 1024) ** 2)


def classify(filename):
    """Return the texture role a Poly Haven map filename denotes, or None.

    Matching is on the lowercased stem so a role is never inferred from a
    directory name or a file extension.
    """
    stem = Path(str(filename)).name.lower()
    stem = stem.rsplit(".", 1)[0] if "." in stem else stem
    for token, role in ROLE_TOKENS:
        if token in stem:
            return role
    return None


def usable_roles(found):
    """Split classified roles into what is packaged and what is set aside."""
    packaged, skipped = {}, {}
    for role, value in found.items():
        if role in ROLES:
            packaged[role] = value
        else:
            skipped[role] = value
    return packaged, skipped


def missing_required(packaged):
    return [role for role in REQUIRED_ROLES if role not in packaged]


def manifest_problems(manifest):
    """Report every reason a generated manifest cannot be packaged.

    Returns a list of human-readable problems; an empty list means the
    manifest is internally consistent and within budget. This is the single
    rule set used by the offline --check mode and by the regression tests.
    """
    problems = []
    if not isinstance(manifest, dict):
        return ["Manifest is not an object"]
    if manifest.get("license") != LICENSE:
        problems.append("Expected %s licensing" % LICENSE)
    if manifest.get("source") != SOURCE:
        problems.append("Expected %r provenance" % SOURCE)
    resolution = manifest.get("resolution")
    if resolution not in RESOLUTIONS:
        problems.append("Unsupported resolution: %r" % (resolution,))
    assets = manifest.get("assets")
    if not isinstance(assets, dict) or not assets:
        return problems + ["Manifest records no assets"]

    total = 0
    for name, record in sorted(assets.items()):
        where = "asset %s" % name
        if name not in ASSETS:
            problems.append("%s is not one of the four supported archives" % where)
            continue
        expected = ASSETS[name]
        if record.get("page") != expected["page"]:
            problems.append("%s records the wrong source page" % where)
        if not _hex64(record.get("archive_sha256")):
            problems.append("%s has no SHA-256 for its source archive" % where)
        if expected["kind"] == "material":
            total += _material_problems(where, record, expected, resolution, problems)
        else:
            total += _model_problems(where, record, problems)
    if total > MAX_PACK_BYTES:
        problems.append("Processed pack is %d bytes, over the %d byte budget"
                        % (total, MAX_PACK_BYTES))
    return problems


def _hex64(value):
    return isinstance(value, str) and len(value) == 64 and all(
        c in "0123456789abcdef" for c in value)


def _material_problems(where, record, expected, resolution, problems):
    surface = record.get("surface")
    if surface != expected["surface"]:
        problems.append("%s declares surface %r, expected %r"
                        % (where, surface, expected["surface"]))
    maps = record.get("maps")
    if not isinstance(maps, dict) or not maps:
        problems.append("%s records no texture maps" % where)
        return 0
    for role in missing_required(maps):
        problems.append("%s is missing its %s map" % (where, role))
    side = RESOLUTIONS.get(resolution)
    total = 0
    for role, entry in sorted(maps.items()):
        label = "%s map %s" % (where, role)
        if role not in ROLES:
            problems.append("%s is not a packaged role" % label)
            continue
        if not isinstance(entry, dict):
            problems.append("%s is malformed" % label)
            continue
        if not _hex64(entry.get("sha256")):
            problems.append("%s has no SHA-256" % label)
        size = entry.get("bytes")
        allowance = max_map_bytes(resolution)
        if not isinstance(size, int) or not 0 < size <= allowance:
            problems.append("%s is %r bytes, over the %d byte allowance for a %s map"
                            % (label, size, allowance, resolution))
        else:
            total += size
        dimensions = entry.get("dimensions")
        if (not isinstance(dimensions, list) or len(dimensions) != 2 or
                dimensions != [side, side]):
            problems.append("%s is %r, expected %sx%s" % (label, dimensions, side, side))
        if entry.get("format") not in ("jpeg", "png"):
            problems.append("%s has an unsupported format: %r" % (label, entry.get("format")))
        # A base colour map carries sRGB; every other map is linear data and
        # must not be written through a colour transform.
        colorspace = entry.get("colorspace")
        wanted = "sRGB" if role == "albedo" else "Non-Color"
        if colorspace != wanted:
            problems.append("%s is %r, expected %r" % (label, colorspace, wanted))
    return total


def _model_problems(where, record, problems):
    model = record.get("model")
    if not isinstance(model, dict):
        problems.append("%s records no processed model" % where)
        return 0
    if not _hex64(model.get("sha256")):
        problems.append("%s model has no SHA-256" % where)
    if model.get("format") != "glb":
        problems.append("%s model is not GLB" % where)
    size = model.get("bytes")
    if not isinstance(size, int) or not 0 < size <= MAX_MODEL_BYTES:
        problems.append("%s model is %r bytes, over the %d byte site-prop budget"
                        % (where, size, MAX_MODEL_BYTES))
        size = 0
    triangles = model.get("triangles")
    if not isinstance(triangles, int) or not 0 < triangles <= MAX_MODEL_TRIANGLES:
        problems.append("%s model has an implausible triangle count: %r" % (where, triangles))
    return size


def summarize(manifest):
    """One readable line per processed asset, for the owner's build report."""
    lines = []
    for name, record in sorted(manifest.get("assets", {}).items()):
        if "maps" in record:
            maps = record["maps"]
            total = sum(m.get("bytes", 0) for m in maps.values() if isinstance(m, dict))
            lines.append("%-18s %-16s %d maps  %7d bytes  %s"
                         % (name, record.get("surface", "-"), len(maps), total,
                            ",".join(sorted(maps))))
        model = record.get("model")
        if isinstance(model, dict):
            lines.append("%-18s %-16s %s triangles  %7d bytes"
                         % (name, "model", model.get("triangles"), model.get("bytes", 0)))
    return lines


PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
# Start-of-frame markers carry the real dimensions; skip the rest.
_JPEG_SOF = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
             0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF}


def image_format(data):
    """Identify a processed map from its own bytes, not its file extension."""
    if data[:8] == PNG_MAGIC:
        return "png"
    if data[:3] == b"\xff\xd8\xff":
        return "jpeg"
    return None


def image_dimensions(data):
    """Return (width, height) for a PNG or JPEG without an image library.

    The pipeline must verify that Blender really wrote the requested
    resolution; trusting the filename would let a silent export failure ship
    a 4K map inside a build budgeted for 1K.
    """
    kind = image_format(data)
    if kind == "png":
        if len(data) < 24 or data[12:16] != b"IHDR":
            raise ValueError("Truncated PNG header")
        width = int.from_bytes(data[16:20], "big")
        height = int.from_bytes(data[20:24], "big")
        if not width or not height:
            raise ValueError("Invalid PNG dimensions")
        return width, height
    if kind == "jpeg":
        offset = 2
        while offset + 9 < len(data):
            if data[offset] != 0xFF:
                offset += 1
                continue
            marker = data[offset + 1]
            if marker in (0xD8, 0x01) or 0xD0 <= marker <= 0xD7:
                offset += 2
                continue
            length = int.from_bytes(data[offset + 2:offset + 4], "big")
            if length < 2:
                raise ValueError("Invalid JPEG segment length")
            if marker in _JPEG_SOF:
                height = int.from_bytes(data[offset + 5:offset + 7], "big")
                width = int.from_bytes(data[offset + 7:offset + 9], "big")
                if not width or not height:
                    raise ValueError("Invalid JPEG dimensions")
                return width, height
            offset += 2 + length
        raise ValueError("No JPEG start-of-frame marker")
    raise ValueError("Expected a PNG or JPEG map")


# Every map is written as JPEG, which is what the existing terrain pack already
# ships for its own nor_gl maps. Saving a float EXR normal as PNG produces a
# 16-bit file of roughly 6 MiB per 1K map, which is ~8 MiB once base64 encoded
# into a bundle that is already near 30 MiB, for a surface that is tiled and
# weathered. Non-colour maps get a higher JPEG quality than base colour to
# limit chroma loss. If visual review shows banding on the normals, raise
# --data-quality, or set this to "png" and accept the size.
NORMAL_FORMAT = "jpeg"


def role_format(role):
    return NORMAL_FORMAT if role == "normal" else "jpeg"


def role_colorspace(role):
    return "sRGB" if role == "albedo" else "Non-Color"


def output_name(asset, role, resolution):
    return "%s-%s-%s.%s" % (asset, role, resolution, role_format(role))
