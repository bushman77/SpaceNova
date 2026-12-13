#!/usr/bin/env python3
"""Prepare SpaceNova Earth terrain data on Linux, macOS or Windows.

Run with Python 3.10+ from any directory. Stop the server and native client
before preparing build inputs. No OS package installation or app launch.
"""
import argparse
import base64
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.request
import venv

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path.home() / ".cache" / "spacenova"
VENV = Path.home() / ".venvs" / "spacenova-terrain"
LOCAL_CORE = ROOT / "apps/core/priv/terrain/earth_arrival.b64"
LOCAL_JS = ROOT / "apps/spacenova_web/assets/js/game/earth_dem_data.mjs"
SOURCE_NAME = "ETOPO_2022_v1_60s_N90W180_surface.tif"
SOURCE_URL = ("https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/data/"
              "60s/60s_surface_elev_gtif/" + SOURCE_NAME)
LICENSE_URL = ("https://dataspace.copernicus.eu/explore-data/data-collections/"
               "copernicus-contributing-missions/collections-description/COP-DEM")
FACES = ("px", "nx", "py", "ny", "pz", "nz")
TILE_BYTES = 4356
LEVEL = 5


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as src:
        while block := src.read(1024 * 1024):
            digest.update(block)
    return digest.hexdigest()


def read_local_pair(core=LOCAL_CORE, js=LOCAL_JS):
    """Return the verified fingerprint or None for the checked-in empty pair."""
    payload = core.read_text(encoding="utf-8").strip()
    source = js.read_text(encoding="utf-8")
    values = {}
    for name in ("DEM_BASE64", "DEM_SHA256", "DEM_DATUM_M", "DEM_ATTRIBUTION"):
        match = re.search(r"^export const " + name + r" = (.+)$", source, re.MULTILINE)
        if not match:
            raise ValueError("Missing client terrain field: " + name)
        values[name] = json.loads(match.group(1))
    if payload == "none" and all(value is None for value in values.values()):
        return None
    raw = base64.b64decode(payload, validate=True)
    digest = hashlib.sha256(raw).hexdigest()
    datum = values["DEM_DATUM_M"]
    if (len(raw) != 323 * 323 * 2 or values["DEM_BASE64"] != payload
            or values["DEM_SHA256"] != digest or type(datum) not in (int, float)
            or not math.isfinite(datum) or not isinstance(values["DEM_ATTRIBUTION"], str)
            or not values["DEM_ATTRIBUTION"]):
        raise ValueError("Local terrain pair is invalid or mismatched")
    return digest


def verify_packs(directory):
    """Verify complete L0-L5 manifest and every immutable pack before reuse."""
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    required = {"format": 1, "body_id": "earth", "datum": "EGM2008",
                "algorithm": "cube-bilinear-v1", "side": 33,
                "tile_bytes": TILE_BYTES, "encoding": "int32-le-decimetres",
                "nodata": -2147483648, "max_level": LEVEL,
                "source": SOURCE_NAME, "source_url": SOURCE_URL}
    if any(manifest.get(k) != v for k, v in required.items()):
        raise ValueError("Incompatible global terrain manifest")
    source_digest = manifest.get("source_sha256", "")
    if not re.fullmatch(r"[0-9a-f]{64}", source_digest):
        raise ValueError("Invalid source fingerprint")
    if manifest.get("revision") != "etopo2022-v1-60s-cube-bilinear-v1-" + source_digest:
        raise ValueError("Invalid terrain revision")
    expected = {(level, face) for level in range(LEVEL + 1) for face in FACES}
    seen = set()
    for pack in manifest["packs"]:
        level, face = pack["level"], pack["face"]
        key = (level, face)
        if key not in expected or key in seen:
            raise ValueError("Invalid or duplicate terrain pack key")
        seen.add(key)
        name = f"L{level:02d}_{face}.bin"
        size = (2 ** level) ** 2 * TILE_BYTES
        path = directory / name
        if (pack["file"] != name or pack["bytes"] != size or
                pack["nodata_samples"] != 0 or path.stat().st_size != size or
                sha256(path) != pack["sha256"]):
            raise ValueError("Invalid terrain pack: " + name)
    if seen != expected:
        raise ValueError("Incomplete terrain pack directory")
    return manifest["revision"]


def venv_python(directory):
    return directory / ("Scripts/python.exe" if os.name == "nt" else "bin/python")


def run(*args):
    subprocess.run([str(arg) for arg in args], cwd=ROOT, check=True)


def prepare_python(directory, offline):
    python = venv_python(directory)
    if not python.is_file():
        print("Creating terrain Python environment:", directory, flush=True)
        venv.EnvBuilder(with_pip=True).create(directory)
    probe = subprocess.run([str(python), "-c", "import numpy, rasterio"],
                           capture_output=True)
    if probe.returncode:
        if offline:
            raise RuntimeError("Offline setup requires numpy and rasterio in the terrain venv")
        run(python, "-m", "pip", "install", "numpy", "rasterio")
    return python


def download(url, destination, offline):
    if destination.is_file():
        print("Using cached source:", destination, flush=True)
        return
    if offline:
        raise FileNotFoundError(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    print("Downloading:", url, flush=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=destination.parent, prefix=".download-",
                                         delete=False) as dst:
            temporary = Path(dst.name)
            with urllib.request.urlopen(url, timeout=90) as src:
                total = src.headers.get("Content-Length")
                size = 0
                while block := src.read(1024 * 1024):
                    dst.write(block)
                    size += len(block)
                if total is not None and size != int(total):
                    raise ValueError("Incomplete source download")
                if size == 0:
                    raise ValueError("Empty source download")
        os.replace(temporary, destination)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--accept-license", action="store_true",
                        help="accept Copernicus GLO-30 terms after reviewing " + LICENSE_URL)
    parser.add_argument("--client-only", action="store_true",
                        help="prepare matching local DEM only; global packs live on server")
    parser.add_argument("--offline", action="store_true",
                        help="use cached sources and installed Python dependencies")
    parser.add_argument("--cache-dir", type=Path, default=CACHE)
    parser.add_argument("--venv-dir", type=Path, default=VENV)
    parser.add_argument("--expected-local-sha256",
                        help="fail if the generated or existing local DEM differs from server")
    parser.add_argument("--repair-local", action="store_true",
                        help="explicitly regenerate an invalid/mismatched local pair")
    args = parser.parse_args()
    if args.expected_local_sha256 and not re.fullmatch(r"[0-9a-fA-F]{64}", args.expected_local_sha256):
        parser.error("--expected-local-sha256 must be a 64-character hexadecimal SHA256")
    cache = args.cache_dir.expanduser().resolve()
    pack_dir = cache / "terrain" / "etopo2022-l5"
    print("Stop Phoenix and the native client before continuing. Generated files stay local.")
    try:
        try:
            digest = read_local_pair()
        except (OSError, ValueError) as error:
            if not args.repair_local:
                raise RuntimeError(f"{error}; preserve your files or rerun with --repair-local") from error
            digest = None
        revision = None
        if not args.client_only and pack_dir.exists():
            try:
                revision = verify_packs(pack_dir)
            except (OSError, ValueError, KeyError, TypeError) as error:
                raise RuntimeError(f"Existing packs failed verification: {error}. "
                                   "Move that directory aside before regenerating; it will not be overwritten.") from error
        if digest is None and not args.accept_license:
            parser.error("Review " + LICENSE_URL + " and pass --accept-license before importing local terrain")
        if digest is None or (not args.client_only and revision is None):
            python = prepare_python(args.venv_dir.expanduser().resolve(), args.offline)
        if digest is None:
            command = [python, ROOT / "scripts/import_earth_dem.py",
                       "--source-dir", cache / "copernicus-dem", "--accept-license"]
            if args.offline:
                command.append("--offline")
            run(*command)
            digest = read_local_pair()
            if digest is None:
                raise RuntimeError("Local import did not produce terrain")
        print("Verified local DEM SHA256:", digest, flush=True)
        if args.expected_local_sha256 and digest != args.expected_local_sha256.lower():
            raise RuntimeError("Local DEM differs from the server fingerprint. "
                               "Do not build/connect until the paired data matches.")
        if not args.client_only and revision is None:
            source = cache / "etopo" / SOURCE_NAME
            download(SOURCE_URL, source, args.offline)
            run(python, ROOT / "scripts/import_global_earth.py", "--self-test")
            run(python, ROOT / "scripts/import_global_earth.py", "--source", source,
                "--output", pack_dir, "--max-level", LEVEL)
            revision = verify_packs(pack_dir)
        if not args.client_only:
            print("Verified global revision:", revision)
            print("Set SPACENOVA_TERRAIN_PACK_DIR to:", pack_dir)
            print("Then start your Phoenix server with that environment variable.")
        print("Recompile Phoenix if hosting locally and rebuild native client assets.")
        print("Run mix precommit and npm test --prefix apps/spacenova_web/assets.")
        print("Do not commit generated local DEM files or terrain source/pack data.")
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        print("Earth terrain setup failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
