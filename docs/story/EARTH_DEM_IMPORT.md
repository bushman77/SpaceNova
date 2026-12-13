# Earth elevation import — development revision 3

The original 16 km × 16 km arrival region is centred at 45° N, 110° W. This slice
uses Copernicus GLO-30 public 2021-release COGs from the AWS Open Data
registry, not an AWS account or paid service. The source is a digital surface
model, not a bare-earth DTM. Source coverage and the license must be verified;
no worldwide import is performed.

References:
- https://registry.opendata.aws/copernicus-dem/
- https://copernicus-dem-30m.s3.amazonaws.com/readme.html
- https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM

## Install locally

Recommended: use [the developer Earth setup workflow](../../README.md#earth-terrain-setup-developer-machines) (`scripts/setup_earth_terrain.py --accept-license --client-only` for remote clients). The manual importer steps below remain available.

Stop Phoenix and Tauri before changing the terrain inputs.

    cd ~/SpaceNova
    python3 -m venv ~/.venvs/spacenova-terrain
    ~/.venvs/spacenova-terrain/bin/python -m pip install numpy rasterio
    # Read and accept the linked Copernicus license before using this flag.
    ~/.venvs/spacenova-terrain/bin/python scripts/import_earth_dem.py --accept-license
    mix test
    npm test --prefix apps/spacenova_web/assets
    mix precommit

If the network blocks downloads, acquire the four named GeoTIFFs using
the public URLs listed by the importer and save them in
~/.cache/spacenova/copernicus-dem (or use --source-dir PATH), then run with
--offline and --accept-license. No credential or TLS bypass is required.

The importer mosaics the four source tiles, crops with padding, reprojects
to a WGS84 azimuthal equidistant metre grid (X east, Z south), and resamples
to 50 m vertices covering ±8050 m. It rejects missing coverage. Samples are
signed little-endian int16 decimetres relative to the centre's EGM2008
elevation. The 323 × 323 grid is 208,658 bytes before base64 encoding.
This is resampled 30 m source data, not 10 m measured detail.

Two tracked build inputs are replaced together (each file individually
atomically): apps/core/priv/terrain/earth_arrival.b64 and
apps/spacenova_web/assets/js/game/earth_dem_data.mjs. Treat the generated
pair as local data until explicitly reviewing redistribution and committing
both files. Restart/recompile Phoenix and rebuild the native client from
the same inputs. The client checks the server's terrain fingerprint and
disables ordinary walking input on mismatch. The JS suite checks identical
payloads and SHA-256. An interrupted import can leave mismatched files;
rerun before building. This is not a hot-swap workflow.

The 140 m level landing pad is retained by grading the imported heights
into the real surrounding surface over the first 600 m. Both samplers
interpolate the same 50 m grid, then use the existing 10 m triangular mesh
contract. The server owns walking/grades. Elevation in the HUD includes the
local EGM2008 datum when the data matches. Procedural vegetation remains
decorative; no real land-cover or hydrology is included.

The committed empty input pair retains the procedural revision 2 default.
Existing X/Z saved positions remain unchanged; their elevations change
with the terrain. Verify walkability and return path before deploying.
Do not deploy a terrain update with players on incompatible slopes.
A production migration/recovery policy, terrain tile service, global
spherical streaming, LOD and imported geography for other regions are
future work.

Adapted data attribution (displayed on the surface HUD):
produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus
Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European
Union and ESA; all rights reserved.

## Verification

A synthetic four-tile GeoTIFF mosaic/reprojection and decimetre encoding
check ran in the editing environment, confirming full coverage,
east/south axes and quantization error at most 0.051 m (including numerical
tolerance). The actual public host could not be resolved by that
environment; no real data was imported. Mix and the full checkout were
unavailable. Core and JS repository tests and live DEM playtesting remain
pending. The user verified procedural terrain rendering in a screenshot
before this milestone.
