#!/usr/bin/env python3
"""Prepare the ESA WorldCover 2021 arrival-region land cover crop.
Use the same numpy/rasterio virtual environment as setup_earth_terrain.py.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
import rasterio
from rasterio.crs import CRS
from rasterio.transform import from_origin
from rasterio.vrt import WarpedVRT
from rasterio.enums import Resampling

from import_earth_dem import atomic_write, LAT, LON

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "apps/spacenova_web/assets/js/game/earth_vegetation_data.mjs"
HALF, STEP, SIDE = 8000, 20, 800
LOCAL = CRS.from_string(f"+proj=aeqd +lat_0={LAT} +lon_0={LON} +datum=WGS84 +units=m +no_defs")
TRANSFORM = from_origin(-HALF, HALF, STEP, STEP)
BASE = "https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/"
NAMES = [f"ESA_WorldCover_10m_2021_v200_N{lat:02d}W111_Map.tif" for lat in (42, 45)]
CLASSES = {10, 20, 30, 40, 50, 60, 70, 80, 90, 95, 100}
CREDIT = ("ESA WorldCover 10 m 2021 v200, © ESA WorldCover consortium, CC BY 4.0. "
          "Cropped and resampled for SpaceNova. https://doi.org/10.5281/zenodo.7254221")


def validate(grid):
    if grid.shape != (SIDE, SIDE) or grid.dtype != np.uint8:
        raise ValueError("Invalid land cover grid")
    if not set(np.unique(grid).tolist()) <= CLASSES:
        raise ValueError("Incomplete or invalid land cover classes")
    return grid


def sample(sources):
    grid = np.zeros((SIDE, SIDE), dtype=np.uint8)
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",
                      GDAL_HTTP_TIMEOUT="90", GDAL_HTTP_MAX_RETRY="3"):
        for source in sources:
            print("Sampling", source, flush=True)
            with rasterio.open(source) as src:
                if src.count != 1 or src.crs != CRS.from_epsg(4326) or src.dtypes[0] != "uint8":
                    raise ValueError("Expected WGS84 single-band WorldCover raster")
                with WarpedVRT(src, crs=LOCAL, transform=TRANSFORM, width=SIDE,
                               height=SIDE, src_nodata=0, nodata=0,
                               resampling=Resampling.nearest) as vrt:
                    data = vrt.read(1)
                    grid[data != 0] = data[data != 0]
    return validate(grid)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true")
    parser.add_argument("--source-dir", type=Path, help="directory with both named source TIFFs")
    parser.add_argument("--cache-dir", type=Path,
                        default=Path.home()/".cache"/"spacenova"/"earth-vegetation")
    args = parser.parse_args()
    cache = args.cache_dir.expanduser() / "worldcover-v200-arrival-20m.json"
    try:
        if cache.is_file() and not args.source_dir:
            old = json.loads(cache.read_text(encoding="utf-8"))
            raw = base64.b64decode(old["base64"], validate=True)
            if hashlib.sha256(raw).hexdigest() != old["sha256"]:
                raise ValueError("Cached crop checksum mismatch")
            grid = validate(np.frombuffer(raw, dtype=np.uint8).reshape(SIDE, SIDE))
        else:
            if args.offline and not args.source_dir:
                raise FileNotFoundError(cache)
            sources = [str(args.source_dir/name) if args.source_dir else BASE+name for name in NAMES]
            grid = sample(sources)
        raw = grid.tobytes()
        record = {"version": 1, "source": "ESA WorldCover 2021 v200", "attribution": CREDIT,
                  "anchor": [LAT, LON], "half": HALF, "step": STEP, "side": SIDE,
                  "base64": base64.b64encode(raw).decode("ascii"),
                  "sha256": hashlib.sha256(raw).hexdigest()}
        content = json.dumps(record, separators=(",", ":"), ensure_ascii=False)
        atomic_write(cache, content + "\n")
        atomic_write(OUTPUT, "// Generated; do not commit local payload.\n"
                     "export const EARTH_VEGETATION_DATA = " + content + "\n")
        values, counts = np.unique(grid, return_counts=True)
        print("Class counts:", dict(zip(values.tolist(), counts.tolist())))
        print("Tree cover:", round(100 * np.count_nonzero(grid == 10)/grid.size, 2), "%")
        print("SHA256:", record["sha256"])
        print(CREDIT)
    except (OSError, ValueError, KeyError, RuntimeError, rasterio.errors.RasterioError) as error:
        print("Earth vegetation setup failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
