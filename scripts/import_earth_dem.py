#!/usr/bin/env python3
"""Import Copernicus GLO-30 into the fixed Earth arrival region.

Requires numpy and rasterio. Uses public, unsigned HTTPS COG downloads;
does not need an AWS account. Run from any directory. Stop the server and
client before replacing the paired build inputs; rebuild both afterwards.
"""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import tempfile
import urllib.request

import numpy as np
import rasterio
from rasterio.crs import CRS
from rasterio.transform import Affine
from rasterio.warp import reproject, Resampling, transform_bounds
from rasterio.merge import merge

ROOT = Path(__file__).resolve().parents[1]
STEP = 50
HALF = 8050
SIDE = 323
LAT, LON = 45, -110
BASE = "https://copernicus-dem-30m.s3.amazonaws.com"
ATTRIBUTION = ("produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 "
               "and © Airbus Defence and Space GmbH 2014-2018 provided under "
               "COPERNICUS by the European Union and ESA; all rights reserved.")
ELIXIR_DATA = ROOT / "apps/core/priv/terrain/earth_arrival.b64"
JS_DATA = ROOT / "apps/spacenova_web/assets/js/game/earth_dem_data.mjs"

def source_names():
    return [f"Copernicus_DSM_COG_10_N{lat:02d}_00_W{abs(lon):03d}_00_DEM"
            for lat in (44, 45) for lon in (-111, -110)]

def obtain(directory, offline):
    directory.mkdir(parents=True, exist_ok=True)
    paths = []
    for name in source_names():
        path = directory / (name + ".tif")
        if not path.is_file():
            if offline:
                raise FileNotFoundError(path)
            print("Downloading", name, flush=True)
            temp = path.with_suffix(".part")
            try:
                with urllib.request.urlopen(f"{BASE}/{name}/{name}.tif", timeout=90) as src, temp.open("wb") as dst:
                    while block := src.read(1024 * 1024):
                        dst.write(block)
                os.replace(temp, path)
            finally:
                temp.unlink(missing_ok=True)
        paths.append(path)
    return paths

def sample_region(paths):
    # AEQD centred at the existing region anchor. X east, Z south.
    # Raster pixel centres correspond to exact game-grid vertices.
    crs = CRS.from_string(f"+proj=aeqd +lat_0={LAT} +lon_0={LON} +datum=WGS84 +units=m +no_defs")
    transform = Affine(STEP, 0, -HALF - STEP / 2, 0, -STEP, HALF + STEP / 2)
    # Mosaic the four source tiles before interpolation so their shared
    # boundaries are sampled as one raster. Crop the mosaic with padding.
    for path in paths:
        with rasterio.open(path) as source:
            if source.count != 1 or source.crs is None or not source.crs.is_geographic:
                raise ValueError(f"Expected geographic single-band DEM: {path}")
    edge = HALF + 200
    bounds = transform_bounds(crs, CRS.from_epsg(4326), -edge, -edge, edge, edge)
    mosaic, source_transform = merge(paths, bounds=bounds, nodata=np.nan,
                                     dtype="float32", target_aligned_pixels=True)
    source = mosaic[0]
    source[(source < -500) | (source > 9000)] = np.nan
    elevations = np.full((SIDE, SIDE), np.nan, dtype=np.float32)
    reproject(
        source=source, destination=elevations,
        src_transform=source_transform, src_crs=CRS.from_epsg(4326),
        src_nodata=np.nan, dst_transform=transform, dst_crs=crs, dst_nodata=np.nan,
        resampling=Resampling.bilinear,
    )
    if not np.isfinite(elevations).all():
        raise ValueError("DEM coverage has missing samples; no output was written")
    return elevations

def encode(elevations):
    if elevations.shape != (SIDE, SIDE) or not np.isfinite(elevations).all():
        raise ValueError("Incomplete region")
    datum = float(elevations[SIDE // 2, SIDE // 2])
    values = np.rint((elevations.astype(np.float64) - datum) * 10)
    if values.min() < -32768 or values.max() > 32767:
        raise ValueError("Elevation range exceeds signed decimetre encoding")
    data = values.astype("<i2").tobytes()
    return data, datum

def atomic_write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False, mode="w", encoding="utf-8") as stream:
        temporary = Path(stream.name)
        stream.write(content)
    try:
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=Path.home() / ".cache/spacenova/copernicus-dem")
    parser.add_argument("--offline", action="store_true", help="use the four cached named COGs")
    parser.add_argument("--accept-license", action="store_true", help="accept Copernicus GLO-30 licence terms")
    args = parser.parse_args()
    if not args.accept_license:
        parser.error("Read https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM and pass --accept-license")
    sources = obtain(args.source_dir, args.offline)
    heights = sample_region(sources)
    data, datum = encode(heights)
    payload = base64.b64encode(data).decode("ascii")
    digest = hashlib.sha256(data).hexdigest()
    js = ("// Generated by scripts/import_earth_dem.py; do not edit by hand.\n"
          + "export const DEM_BASE64 = " + json.dumps(payload) + "\n"
          + "export const DEM_SHA256 = " + json.dumps(digest) + "\n"
          + "export const DEM_DATUM_M = " + json.dumps(datum) + "\n"
          + "export const DEM_ATTRIBUTION = " + json.dumps(ATTRIBUTION, ensure_ascii=False) + "\n")
    atomic_write(ELIXIR_DATA, payload + "\n")
    atomic_write(JS_DATA, js)
    print(f"Imported {SIDE}x{SIDE} samples, datum {datum:.1f} m EGM2008")
    print(f"Range {heights.min():.1f} to {heights.max():.1f} m; SHA256 {digest}")
    print(ATTRIBUTION)
    print("Rebuild Phoenix and the native client together before playing.")

if __name__ == "__main__":
    main()
