#!/usr/bin/env python3
"""Build SpaceNova's near-tree asset pack from the inspected local archives."""
import argparse
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

from inspect_earth_tree_sources import unpack
from setup_earth_tree_models import inspect_glb, MAX_BYTES, MAX_TRIANGLES

ROOT = Path(__file__).resolve().parents[1]
PREPARE = ROOT / "scripts/blender_prepare_tree.py"
SPECIMENS = {"pine": "pine_tree_01_b_LOD2", "fir": "fir_tree_01_c_LOD2"}


def validate_tree(data):
    if len(data) >= 20 and data[:4] == b"glTF":
        length = struct.unpack_from("<I", data, 12)[0]
        doc = json.loads(data[20:20+length])
        print("GLB required extensions:", doc.get("extensionsRequired", []),
              "; used:", doc.get("extensionsUsed", []), flush=True)
    count = inspect_glb(data)
    length = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20+length])
    materials = doc.get("materials", [])
    print("GLB materials:", [(m.get("name"), m.get("alphaMode", "OPAQUE"),
                             "baseColorTexture" in m.get("pbrMetallicRoughness", {}))
                            for m in materials], flush=True)
    foliage = [m for m in materials if "_twig" in m.get("name", "")]
    if not foliage or not all(m.get("alphaMode") == "MASK" and
                              "baseColorTexture" in m.get("pbrMetallicRoughness", {})
                              for m in foliage):
        raise ValueError("Expected textured MASK mode on every twig material")
    for material in foliage:
        index = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        image = doc["images"][doc["textures"][index]["source"]]
        if image.get("mimeType") != "image/png":
            raise ValueError("Foliage base-color texture must preserve alpha as PNG")
        view = doc["bufferViews"][image["bufferView"]]
        bin_start = 20 + length + 8
        offset = bin_start + view.get("byteOffset", 0)
        png = data[offset:offset+view["byteLength"]]
        if not png.startswith(b"\x89PNG\r\n\x1a\n") or len(png) < 26 or png[25] not in (4, 6):
            raise ValueError("Foliage PNG has no explicit alpha channel")
    if not all("TEXCOORD_0" in p["attributes"]
               for mesh in doc.get("meshes", []) for p in mesh.get("primitives", [])):
        raise ValueError("Export lost UV coordinates")
    return count


def command(blender, source, specimen, output, resolution, target=14000, impostor=None):
    args = [blender, "--background", "--factory-startup", "--disable-autoexec",
            str(source), "--python-exit-code", "1", "--python", str(PREPARE),
            "--", "--object", specimen, "--output", str(output),
            "--texture-size", str(resolution), "--target", str(target)]
    if impostor is not None:
        args.extend(["--impostor", str(impostor)])
    return args


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pine", type=Path, default=Path.home()/"Downloads"/"pine_tree_01_4k.blend.zip")
    parser.add_argument("--fir", type=Path, default=Path.home()/"Downloads"/"fir_tree_01_4k.blend.zip")
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--cache-dir", type=Path, default=Path.home()/".cache"/"spacenova"/"tree-sources")
    parser.add_argument("--texture-size", type=int, choices=(512, 1024), default=1024)
    args = parser.parse_args()
    try:
        blender = shutil.which(args.blender)
        if not blender:
            raise ValueError("Blender executable not found")
        cache = args.cache_dir.expanduser().resolve()
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            outputs = {}
            for name, specimen in SPECIMENS.items():
                source = unpack(getattr(args, name).expanduser().resolve(), cache)
                output = Path(temp) / (name + ".glb")
                for resolution in ([1024, 512] if args.texture_size == 1024 else [512]):
                    output.unlink(missing_ok=True)
                    subprocess.run(command(blender, source, specimen, output, resolution), check=True)
                    data = output.read_bytes()
                    if len(data) > MAX_BYTES and resolution == 1024:
                        print("Retrying with 512px maps to meet 8 MiB budget", flush=True)
                        continue
                    count = validate_tree(data)
                    print(f"Verified {name}: {count:,} triangles / {len(data):,} bytes", flush=True)
                    # Keep validated specimen available even if the other one fails.
                    shutil.copy2(output, cache/(name+"-near.glb"))
                    break
                outputs[name] = output
            subprocess.run([sys.executable, str(ROOT/"scripts/setup_earth_tree_models.py"),
                            "--pine", str(outputs["pine"]), "--fir", str(outputs["fir"])], check=True)
            for name, output in outputs.items():
                shutil.copy2(output, cache/(name+"-near.glb"))
        print("Near-tree pack ready. Original archives unchanged.")
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error,
            zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Tree preparation failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
