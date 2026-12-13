#!/usr/bin/env python3
"""Inspect the owner's local Poly Haven architectural archives, read only.

Extracts each supported archive once into a SHA-256 addressed cache and
reports the texture maps, Blender materials, mesh geometry and texture
references it actually contains. The original archives are never modified,
and no archive outside the four supported names is ever touched.

Offline use:  python3 scripts/inspect_earth_architecture_sources.py --check
"""
import argparse
import json
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import sys
import tempfile
import zipfile

from earth_architecture_assets import ASSETS, classify
from inspect_earth_tree_sources import digest, safe_members

ROOT = Path(__file__).resolve().parents[1]
INSPECTOR = ROOT / "scripts/blender_inspect_architecture.py"
DEFAULT_CACHE = Path.home() / ".cache" / "spacenova" / "architecture-sources"


def archive_contents(path):
    """List the safe members of an archive and classify its texture maps."""
    with zipfile.ZipFile(path) as archive:
        members = list(safe_members(archive))
    blends = sorted(i.filename for i in members if i.filename.lower().endswith(".blend"))
    textures = {}
    for info in members:
        name = PurePosixPath(info.filename).name
        role = classify(name)
        if role is None or name.lower().endswith(".blend"):
            continue
        textures.setdefault(role, []).append({"file": info.filename, "bytes": info.file_size})
    others = sorted(i.filename for i in members
                    if not i.filename.lower().endswith(".blend")
                    and classify(PurePosixPath(i.filename).name) is None
                    and not i.filename.endswith("/"))
    return {"blends": blends, "textures": textures, "unclassified": others,
            "members": len(members)}


def extract(path, cache):
    """Extract an archive into the cache exactly once; return its .blend.

    The archive layout is observed rather than assumed: every .blend found is
    reported, and the shallowest path is selected deterministically.
    """
    if path.suffix.lower() != ".zip" or not path.is_file():
        raise ValueError("Missing ZIP archive: " + str(path))
    contents = archive_contents(path)
    if not contents["blends"]:
        raise ValueError("No .blend inside " + path.name)
    chosen = min(contents["blends"], key=lambda name: (name.count("/"), len(name), name))
    target = cache / digest(path)
    blend = target / chosen
    if not target.exists():
        cache.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(path) as archive:
            with tempfile.TemporaryDirectory(dir=cache) as temp:
                staging = Path(temp) / "source"
                staging.mkdir()
                archive.extractall(staging, list(safe_members(archive)))
                staging.rename(target)
    if not blend.is_file():
        raise ValueError("Incomplete cached archive: " + str(target))
    return blend, contents


def inspect_command(blender, blend, report):
    """Build the Blender inspection command.

    The report path is passed as a named argument because
    blender_inspect_architecture.py declares --output; a bare positional made
    argparse exit 2 before any inspection ran.
    """
    return [blender, "--background", "--factory-startup", "--disable-autoexec",
            str(blend), "--python-exit-code", "1", "--python", str(INSPECTOR), "--",
            "--output", str(report)]


def selected(names):
    if not names:
        return list(ASSETS)
    unknown = [name for name in names if name not in ASSETS]
    if unknown:
        raise ValueError("Unsupported asset(s): " + ", ".join(unknown))
    return list(names)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=Path.home() / "Downloads",
                        help="directory holding the four supported archives")
    parser.add_argument("--asset", action="append", dest="assets", default=[],
                        choices=sorted(ASSETS), help="restrict to specific assets")
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    parser.add_argument("--check", action="store_true",
                        help="offline: report archive contents without running Blender")
    args = parser.parse_args()
    try:
        source = args.source_dir.expanduser().resolve()
        cache = args.cache_dir.expanduser().resolve()
        blender = None
        if not args.check:
            blender = shutil.which(args.blender)
            if not blender:
                raise ValueError("Blender executable not found: " + args.blender
                                 + " (use --check to inspect archives offline)")
        cache.mkdir(parents=True, exist_ok=True)
        failures = []
        for name in selected(args.assets):
            spec = ASSETS[name]
            path = source / spec["archive"]
            print("\n=== %s (%s, %s) ===" % (name.upper(), spec["kind"], spec["page"]))
            if not path.is_file():
                print("MISSING:", path)
                failures.append(name)
                continue
            try:
                blend, contents = extract(path, cache)
            except (OSError, ValueError, zipfile.BadZipFile) as error:
                print("UNREADABLE:", error)
                failures.append(name)
                continue
            print("Archive:", path.name, "sha256", digest(path))
            print("Members:", contents["members"], "| blends:", ", ".join(contents["blends"]))
            for role, files in sorted(contents["textures"].items()):
                print("  %-16s %s" % (role, ", ".join(
                    "%s (%d bytes)" % (PurePosixPath(f["file"]).name, f["bytes"])
                    for f in files)))
            if contents["unclassified"]:
                print("  unclassified:", ", ".join(contents["unclassified"]))
            print("Extracted blend:", blend)
            if args.check:
                continue
            report = cache / (name + "-inspection.json")
            report.unlink(missing_ok=True)
            subprocess.run(inspect_command(blender, blend, report), check=True)
            print(json.dumps(json.loads(report.read_text(encoding="utf-8")), indent=2))
            print("Report:", report, flush=True)
        if failures:
            print("\nUnavailable or unreadable:", ", ".join(failures), file=sys.stderr)
            print("Originals are unchanged. Nothing was deleted.", file=sys.stderr)
            return 1
        print("\nInspection complete. Original archives are unchanged.")
    except (OSError, ValueError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Architecture inspection failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
