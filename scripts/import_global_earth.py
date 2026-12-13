#!/usr/bin/env python3
"""Build immutable coarse Earth cube-sphere elevation packs from local ETOPO.

Requires numpy and rasterio (same environment as import_earth_dem.py).
No network access, no modification of the original arrival DEM or client assets.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile

import numpy as np

FACES = ("px", "nx", "py", "ny", "pz", "nz")
SIDE = 33
INTERVALS = SIDE - 1
TILE_BYTES = SIDE * SIDE * 4
NODATA = -2147483648
ALGORITHM = "cube-bilinear-v1"
DATUM = "EGM2008"
SOURCE_NAME = "ETOPO_2022_v1_60s_N90W180_surface.tif"
SOURCE_URL = ("https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/data/"
              "60s/60s_surface_elev_gtif/" + SOURCE_NAME)


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(1024 * 1024):
            digest.update(block)
    return digest.hexdigest()


def directions(face, level, i, j):
    # Use integer face coordinates so adjacent cells and cube faces produce
    # exactly the same shared direction vector before converting to lat/lon.
    extent = (1 << level) * INTERVALS
    u, v = np.meshgrid(
        2 * (i * INTERVALS + np.arange(SIDE)) - extent,
        2 * (j * INTERVALS + np.arange(SIDE)) - extent,
    )
    one = np.full_like(u, extent)
    return {
        "px": (one, u, v), "nx": (-one, -u, v),
        "py": (-u, one, v), "ny": (u, -one, v),
        "pz": (-v, u, one), "nz": (v, u, -one),
    }[face]


def tile_angles(face, level, i, j):
    x, y, z = directions(face, level, i, j)
    horizontal = np.hypot(x, y)
    lat = np.degrees(np.arctan2(z, horizontal))
    lon = np.degrees(np.arctan2(y, x))
    lon = np.where(horizontal == 0, 0.0, (lon + 180.0) % 360.0 - 180.0)
    return lat, lon


def sample_global(grid, lat, lon):
    """Bilinear on pixel centres; periodic longitude, nearest polar row."""
    height, width = grid.shape
    x = ((lon + 180.0) * width / 360.0 - 0.5) % width
    y = np.clip((90.0 - lat) * height / 180.0 - 0.5, 0, height - 1)
    x0, y0 = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    x1, y1 = (x0 + 1) % width, np.minimum(y0 + 1, height - 1)
    u, v = x - x0, y - y0
    a, b = grid[y0, x0], grid[y0, x1]
    c, d = grid[y1, x0], grid[y1, x1]
    valid = np.isfinite(a) & np.isfinite(b) & np.isfinite(c) & np.isfinite(d)
    heights = (1-v)*((1-u)*a+u*b) + v*((1-u)*c+u*d)
    valid &= np.isfinite(heights) & (np.abs(heights) <= 100000)
    encoded = np.full(lat.shape, NODATA, dtype="<i4")
    encoded[valid] = np.rint(heights[valid] * 10).astype("<i4")
    return encoded


def tile(grid, face, level, i, j):
    return sample_global(grid, *tile_angles(face, level, i, j))


def validate_source_metadata(src):
    from rasterio.crs import CRS
    from rasterio.transform import from_bounds

    expected = from_bounds(-180, -90, 180, 90, 21600, 10800)
    # NOAA may encode WGS84 alone or the compound WGS84 + EGM2008 CRS.
    # EPSG:9518 is exactly EPSG:4326 + EPSG:3855, in metres.
    allowed_crs = (CRS.from_epsg(4326), CRS.from_epsg(9518))
    if (src.count != 1 or (src.width, src.height) != (21600, 10800)
            or src.crs not in allowed_crs
            or not src.transform.almost_equals(expected, precision=1e-9)):
        raise ValueError(
            "Expected north-up WGS84 global ETOPO 60s pixel-centred raster; "
            f"got bands={src.count}, size={src.width}x{src.height}, "
            f"CRS={src.crs}, transform={src.transform!r}, bounds={src.bounds}"
        )


def load_source(path):
    import rasterio

    with rasterio.open(path) as src:
        validate_source_metadata(src)
        # Roughly 0.94 GB float32 plus temporary mask; never load at game runtime.
        grid = src.read(1, out_dtype="float32", masked=True).filled(np.nan)
    return grid


def write_packs(grid, output, max_level, source_digest):
    """Build levels 0..max_level, six row-major tile packs per level."""
    revision = f"etopo2022-v1-60s-{ALGORITHM}-{source_digest}"
    manifest = {
        "format": 1, "body_id": "earth", "revision": revision,
        "datum": DATUM, "source": SOURCE_NAME, "source_url": SOURCE_URL,
        "source_sha256": source_digest, "algorithm": ALGORITHM,
        "side": SIDE, "tile_bytes": TILE_BYTES, "encoding": "int32-le-decimetres",
        "nodata": NODATA, "max_level": max_level,
        "attribution": "NOAA National Centers for Environmental Information, ETOPO 2022",
        "packs": [],
    }
    for level in range(max_level + 1):
        size = 1 << level
        for face in FACES:
            name = f"L{level:02d}_{face}.bin"
            path = output / name
            missing = 0
            with path.open("wb") as stream:
                for j in range(size):
                    for i in range(size):
                        values = tile(grid, face, level, i, j)
                        missing += int(np.count_nonzero(values == NODATA))
                        stream.write(values.tobytes(order="C"))
            length = size * size * TILE_BYTES
            if path.stat().st_size != length:
                raise ValueError("Unexpected pack length")
            manifest["packs"].append({
                "level": level, "face": face, "file": name,
                "bytes": length, "sha256": sha256(path), "nodata_samples": missing,
            })
        print(f"Level {level}: {6 * size * size} tiles", flush=True)
    (output / "manifest.json").write_text(
        json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return manifest


def test_source_metadata():
    from types import SimpleNamespace
    from rasterio.crs import CRS
    from rasterio.transform import from_bounds

    transform = from_bounds(-180, -90, 180, 90, 21600, 10800)
    metadata = dict(count=1, width=21600, height=10800,
                    transform=transform, bounds=(-180, -90, 180, 90))
    for crs in (CRS.from_epsg(4326), CRS.from_epsg(9518)):
        validate_source_metadata(SimpleNamespace(crs=crs, **metadata))
    for changes in ({"crs": CRS.from_epsg(3857)},
                    {"crs": CRS.from_epsg(9707)},
                    {"width": 21601},
                    {"transform": from_bounds(-179, -90, 180, 90, 21600, 10800)}):
        fields = dict(metadata, crs=CRS.from_epsg(4326))
        fields.update(changes)
        try:
            validate_source_metadata(SimpleNamespace(**fields))
        except ValueError as error:
            assert "CRS=" in str(error) and "size=" in str(error)
        else:
            raise AssertionError("Invalid raster metadata accepted")


def self_test():
    test_source_metadata()
    # Synthetic global pixel-centred source; verify all cube-face shared
    # directions, adjacent tiles, parent/child vertices and binary layout.
    grid = np.arange(8 * 16, dtype=np.float32).reshape(8, 16) - 64
    edges = {}
    for face in FACES:
        data = tile(grid, face, 0, 0, 0)
        xyz = directions(face, 0, 0, 0)
        for j in range(SIDE):
            for i in range(SIDE):
                if i in (0, INTERVALS) or j in (0, INTERVALS):
                    key = tuple(int(a[j, i]) for a in xyz)
                    edges.setdefault(key, []).append(int(data[j, i]))
        assert np.array_equal(data[:17, :17], tile(grid, face, 1, 0, 0)[::2, ::2])
        assert np.array_equal(tile(grid, face, 1, 0, 0)[:, -1],
                              tile(grid, face, 1, 1, 0)[:, 0])
    assert all(len(v) in (2, 3) and len(set(v)) == 1 for v in edges.values())
    a = sample_global(grid, np.array([0., 0.]), np.array([-180., 180.]))
    assert a[0] == a[1]
    assert sample_global(np.full_like(grid, np.nan),
                         np.array([0.]), np.array([0.]))[0] == NODATA
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        manifest = write_packs(grid, directory, 1, "synthetic")
        assert len(manifest["packs"]) == 12
        for item in manifest["packs"]:
            path = directory / item["file"]
            assert path.stat().st_size == item["bytes"]
            assert sha256(path) == item["sha256"]
            assert item["nodata_samples"] == 0
        raw = (directory / "L01_px.bin").read_bytes()
        assert raw[TILE_BYTES:2*TILE_BYTES] == tile(grid, "px", 1, 1, 0).tobytes()
    print("Synthetic planetary elevation importer tests passed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path)
    parser.add_argument("--output", type=Path,
                        default=Path.home() / ".cache/spacenova/terrain/etopo2022-l5")
    parser.add_argument("--max-level", type=int, choices=range(8), default=5)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return
    if args.source is None:
        parser.error("--source is required; obtain the NOAA surface GeoTIFF first")
    if args.output.exists():
        parser.error("Output exists; choose a new immutable output directory")
    digest = sha256(args.source)
    grid = load_source(args.source)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix=".etopo-", dir=args.output.parent))
    try:
        manifest = write_packs(grid, staging, args.max_level, digest)
        staging.rename(args.output)
    finally:
        if staging.exists():
            shutil.rmtree(staging)
    print("Revision:", manifest["revision"])
    print("Pack directory:", args.output)
    print("Raw pack bytes:", sum(p["bytes"] for p in manifest["packs"]))
    print("No-data samples:", sum(p["nodata_samples"] for p in manifest["packs"]))
    print("Offline packs only; not yet loaded by Phoenix or the client.")


if __name__ == "__main__":
    main()
