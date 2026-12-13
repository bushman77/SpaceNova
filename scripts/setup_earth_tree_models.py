#!/usr/bin/env python3
"""Embed two locally optimized, self-contained Poly Haven GLB tree models.
Download assets from https://polyhaven.com/models/nature/trees and optimize
one specimen per model in Blender before importing. No runtime downloads.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import struct
import sys

from setup_earth_materials import atomic_write

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "apps/spacenova_web/assets/js/game/earth_tree_models_data.mjs"
MAX_BYTES = 8 * 1024 * 1024
MAX_TRIANGLES = 15000
# Built into Three.js GLTFLoader without extra decoders.
SUPPORTED_EXTENSIONS = frozenset({
    "KHR_texture_transform", "KHR_materials_ior", "KHR_materials_specular",
    "KHR_materials_unlit", "KHR_materials_emissive_strength",
    "KHR_materials_clearcoat", "KHR_materials_sheen",
    "KHR_materials_transmission", "KHR_materials_volume",
    "KHR_materials_iridescence", "KHR_materials_anisotropy",
})


def inspect_glb(data):
    if len(data) < 20 or len(data) > MAX_BYTES:
        raise ValueError("GLB must be at most 8 MiB")
    magic, version, size = struct.unpack_from("<4sII", data)
    length, kind = struct.unpack_from("<I4s", data, 12)
    if magic != b"glTF" or version != 2 or size != len(data) or kind != b"JSON" or 20+length > size:
        raise ValueError("Invalid GLB 2.0 header")
    doc = json.loads(data[20:20+length])
    required = set(doc.get("extensionsRequired", []))
    unsupported = required - SUPPORTED_EXTENSIONS
    if unsupported:
        raise ValueError("Unsupported required GLB extensions: " + ", ".join(sorted(unsupported)))
    if doc.get("skins") or doc.get("animations"):
        raise ValueError("Tree GLB must not contain skins or animations")
    decoder_extensions = {"KHR_draco_mesh_compression", "EXT_meshopt_compression",
                          "KHR_texture_basisu", "EXT_texture_webp", "EXT_texture_avif"}
    used = decoder_extensions & set(doc.get("extensionsUsed", []))
    if used:
        raise ValueError("Decoder-dependent GLB extensions: " + ", ".join(sorted(used)))
    if any("uri" in b for b in doc.get("buffers", [])) or any("uri" in i for i in doc.get("images", [])):
        raise ValueError("Embed all buffers and images inside the GLB")
    if len(doc.get("images", [])) > 8:
        raise ValueError("At most eight embedded images per tree")
    count = 0
    primitives = 0
    for mesh in doc.get("meshes", []):
        for p in mesh.get("primitives", []):
            if p.get("mode", 4) != 4 or p.get("targets"):
                raise ValueError("Only static triangle primitives are supported")
            accessor = p.get("indices", p["attributes"]["POSITION"])
            count += (doc["accessors"][accessor]["count"] + 2)//3
            primitives += 1
    if not 0 < count <= MAX_TRIANGLES or not 0 < primitives <= 8:
        raise ValueError(f"Budget exceeded: {count} triangles / {primitives} primitives")
    return count


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pine", required=True, type=Path)
    parser.add_argument("--fir", required=True, type=Path)
    args = parser.parse_args()
    try:
        models = {}
        for name in ("pine", "fir"):
            data = getattr(args, name).read_bytes()
            count = inspect_glb(data)
            models[name] = {"base64": base64.b64encode(data).decode("ascii"),
                            "sha256": hashlib.sha256(data).hexdigest(), "triangles": count}
            print(name, count, "triangles", len(data), "bytes")
        record = {"source": "Poly Haven / CC0", "models": models}
        atomic_write(OUTPUT, ("// Generated locally; do not commit payload.\n"
                     "export const EARTH_TREE_MODELS = "
                     + json.dumps(record, separators=(",", ":")) + "\n").encode("utf-8"))
        print("Rebuild native and SBS assets. Source models: Poly Haven pine_tree_01 and fir_tree_01.")
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error) as error:
        print("Tree model setup failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
