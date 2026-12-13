#!/usr/bin/env python3
"""Inspect local Poly Haven Blender ZIPs without modifying the originals.

Extract once into a SHA256-addressed cache; run Blender with autoexec disabled.
The report is used to select complete tree specimens before decimation.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
INSPECTOR = ROOT / "scripts/blender_inspect_tree.py"
MAX_EXPANDED = 12 * 1024**3


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(1024 * 1024):
            result.update(block)
    return result.hexdigest()


def safe_members(archive):
    total = 0
    seen = set()
    for info in archive.infolist():
        name = PurePosixPath(info.filename)
        if (name.is_absolute() or not name.parts or ".." in name.parts
                or "\\" in info.filename or ":" in info.filename
                or stat.S_ISLNK(info.external_attr >> 16)):
            raise ValueError("Unsafe archive member: " + info.filename)
        key = name.as_posix().casefold()
        if key in seen:
            raise ValueError("Duplicate archive member: " + info.filename)
        seen.add(key)
        total += info.file_size
        if total > MAX_EXPANDED:
            raise ValueError("Archive exceeds 12 GiB expanded limit")
        yield info


def unpack(path, cache):
    if path.suffix.lower() != ".zip" or not path.is_file():
        raise ValueError("Missing ZIP archive: " + str(path))
    print("Checking archive:", path.name, flush=True)
    target = cache / digest(path)
    with zipfile.ZipFile(path) as archive:
        members = list(safe_members(archive))
        blends = [i.filename for i in members if i.filename.lower().endswith(".blend")]
        if len(blends) != 1:
            raise ValueError("Expected exactly one .blend; found: " + repr(blends))
        blend = target / blends[0]
        if not target.exists():
            cache.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(dir=cache) as temp:
                staging = Path(temp) / "source"
                staging.mkdir()
                archive.extractall(staging, members)
                staging.rename(target)
        if not blend.is_file():
            raise ValueError("Incomplete cached archive: " + str(target))
    return blend


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pine", type=Path, default=Path.home()/"Downloads"/"pine_tree_01_4k.blend.zip")
    parser.add_argument("--fir", type=Path, default=Path.home()/"Downloads"/"fir_tree_01_4k.blend.zip")
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--cache-dir", type=Path, default=Path.home()/".cache"/"spacenova"/"tree-sources")
    args = parser.parse_args()
    try:
        blender = shutil.which(args.blender)
        if not blender:
            raise ValueError("Blender executable not found: " + args.blender)
        cache = args.cache_dir.expanduser().resolve()
        cache.mkdir(parents=True, exist_ok=True)
        for name in ("pine", "fir"):
            blend = unpack(getattr(args, name).expanduser().resolve(), cache)
            report = cache / (name + "-inspection.json")
            report.unlink(missing_ok=True)
            subprocess.run([blender, "--background", "--factory-startup",
                            "--disable-autoexec", str(blend), "--python-exit-code", "1",
                            "--python", str(INSPECTOR), "--", str(report)], check=True)
            data = json.loads(report.read_text(encoding="utf-8"))
            print("\n=== " + name.upper() + " SOURCE ===")
            print("Blend:", blend)
            print(json.dumps(data, indent=2))
            print("Report:", report, flush=True)
        print("\nInspection complete. Original ZIPs and .blend files are unchanged.")
    except (OSError, ValueError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Tree inspection failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
