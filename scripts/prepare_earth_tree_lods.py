#!/usr/bin/env python3
"""Extend the verified local near pack with middle meshes and impostors.

Original archives and near models remain untouched. No network downloads.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

from inspect_earth_tree_sources import unpack
from blender_prepare_tree import MIDDLE_TRIANGLE_LIMIT
from prepare_earth_tree_models import command, validate_tree, SPECIMENS
from setup_earth_tree_models import OUTPUT
from setup_earth_materials import atomic_write

# Disconnected foliage geometry may reach a collapse floor above the
# requested target. Validate the actual export, not the requested ratio.
MID_LIMIT = MIDDLE_TRIANGLE_LIMIT
MID_BYTES = 4 * 1024 * 1024
PNG_BYTES = 2 * 1024 * 1024


def record(data, **extra):
    return {"base64": base64.b64encode(data).decode("ascii"),
            "sha256": hashlib.sha256(data).hexdigest(), **extra}


def mid_record(data):
    count = validate_tree(data)
    if count > MID_LIMIT or len(data) > MID_BYTES:
        raise ValueError(f"Mid model budget exceeded: {count} triangles / {len(data)} bytes")
    return record(data, triangles=count)


def impostor_record(data):
    if (not 33 <= len(data) <= PNG_BYTES or
            data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR"):
        raise ValueError("Invalid or oversized tree impostor PNG")
    if struct.unpack_from(">II", data, 16) != (512, 512) or data[24:26] != b"\x08\x06":
        raise ValueError("Expected a 512x512 8-bit RGBA impostor")
    return record(data, width=512, height=512)


def check_pack():
    """Verify generated payloads before a native/SBS rebuild, without Blender."""
    prefix = "export const EARTH_TREE_MODELS = "
    text = OUTPUT.read_text(encoding="utf-8")
    if prefix not in text:
        raise ValueError("Missing generated tree pack; run prepare_earth_tree_lods.py")
    pack = json.loads(text.split(prefix, 1)[1])
    if not isinstance(pack, dict):
        raise ValueError("Tree pack is absent; run prepare_earth_tree_lods.py")
    for name in SPECIMENS:
        for key, validator in (("models", validate_tree), ("middle", mid_record),
                               ("impostors", impostor_record)):
            item = pack.get(key, {}).get(name)
            if not isinstance(item, dict):
                raise ValueError(f"Missing {name} {key}; run prepare_earth_tree_lods.py")
            data = base64.b64decode(item["base64"], validate=True)
            if hashlib.sha256(data).hexdigest() != item["sha256"]:
                raise ValueError(f"Checksum mismatch: {name} {key}")
            validator(data)
            print(f"Pack OK: {name} {key}: {len(data):,} bytes", flush=True)
    print("Complete tree LOD pack verified; rebuild native and SBS assets.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Validate existing pack only; no Blender")
    parser.add_argument("--reuse-cache", action="store_true",
                        help="Reuse previously validated middle GLBs and PNGs when available")
    parser.add_argument("--pine", type=Path, default=Path.home()/"Downloads"/"pine_tree_01_4k.blend.zip")
    parser.add_argument("--fir", type=Path, default=Path.home()/"Downloads"/"fir_tree_01_4k.blend.zip")
    parser.add_argument("--cache-dir", type=Path, default=Path.home()/".cache"/"spacenova"/"tree-sources")
    parser.add_argument("--blender", default="blender")
    args = parser.parse_args()
    try:
        if args.check:
            check_pack()
            return 0
        blender = shutil.which(args.blender)
        if not blender:
            raise ValueError("Blender executable not found")
        cache = args.cache_dir.expanduser().resolve()
        models, middle, impostors = {}, {}, {}
        # Validate the complete existing near pack before doing expensive work.
        for name in SPECIMENS:
            near = cache/(name+"-near.glb")
            data = near.read_bytes()
            models[name] = record(data, triangles=validate_tree(data))
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            for name, specimen in SPECIMENS.items():
                source = unpack(getattr(args, name).expanduser().resolve(), cache)
                mid = Path(temp)/(name+"-mid.glb")
                png = Path(temp)/(name+"-impostor.png")
                if args.reuse_cache:
                    try:
                        cached_png = cache/png.name
                        impostors[name] = impostor_record(cached_png.read_bytes())
                        shutil.copy2(cached_png, png)
                    except (OSError, ValueError):
                        pass
                    if png.is_file():
                        try:
                            cached_mid = cache/mid.name
                            middle[name] = mid_record(cached_mid.read_bytes())
                            print(f"Reusing validated {name} middle and impostor", flush=True)
                            continue
                        except (OSError, ValueError, KeyError, IndexError, TypeError, struct.error):
                            pass
                args_blender = command(blender, source, specimen, mid, 256,
                                       target=5500, impostor=None if png.is_file() else png)
                args_blender.append("--preserve-materials")
                subprocess.run(args_blender, check=True)
                impostors[name] = impostor_record(png.read_bytes())
                shutil.copy2(png, cache/png.name)
                middle[name] = mid_record(mid.read_bytes())
                print(f"Verified {name} middle: {middle[name]['triangles']} triangles; impostor {png.stat().st_size} bytes", flush=True)
                shutil.copy2(mid, cache/mid.name)
            pack = {"source": "Poly Haven / CC0", "models": models,
                    "middle": middle, "impostors": impostors}
            atomic_write(OUTPUT, ("// Generated locally; do not commit payload.\n"
                         "export const EARTH_TREE_MODELS = "
                         + json.dumps(pack, separators=(",", ":")) + "\n").encode("utf-8"))
        print("Full tree LOD pack ready. Rebuild native and SBS assets.")
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error,
            zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Tree LOD preparation failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
