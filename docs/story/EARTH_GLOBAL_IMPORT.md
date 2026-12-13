# Earth global elevation import — coarse development dataset

NOAA ETOPO 2022 v1, 60 arc-second ice surface GeoTIFF, supplies globally gridded land elevation and bathymetry. This is a coarse bare-earth relief source, not a land-cover mask or walkable 30 m terrain. EGM2008 heights are not yet converted to SpaceNova's reference sphere.

Sources: https://www.ncei.noaa.gov/products/etopo-global-relief-model ; https://essd.copernicus.org/articles/17/1835/2025/ ; https://doi.org/10.25921/fd45-gt74. Review NOAA and contributing-source terms and attribution before redistributing derived game assets. Do not commit the source raster or packs.

Recommended: `python3 scripts/setup_earth_terrain.py --accept-license` (Windows: `py -3`), which also verifies existing packs and prints the server environment path. See [developer setup](../../README.md#earth-terrain-setup-developer-machines). Clients joining a configured host need only `--client-only`.

For manual import, from the repository root, reuse the existing numpy/rasterio venv:

    ~/.venvs/spacenova-terrain/bin/python scripts/import_global_earth.py --self-test
    mkdir -p ~/.cache/spacenova/etopo
    curl --fail --location --continue-at - --output ~/.cache/spacenova/etopo/ETOPO_2022_v1_60s_N90W180_surface.tif https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/data/60s/60s_surface_elev_gtif/ETOPO_2022_v1_60s_N90W180_surface.tif
    ~/.venvs/spacenova-terrain/bin/python scripts/import_global_earth.py --source ~/.cache/spacenova/etopo/ETOPO_2022_v1_60s_N90W180_surface.tif --max-level 5

The download is about 444 MiB; source float32 array is about 0.94 GB plus transient mask/overhead. Levels 0–5 produce 8,190 tiles, 35,675,640 bytes of uncompressed packs (~34 MiB), plus manifest. Level 5 is deliberately coarse; even its highest detail is only appropriate for distant terrain, not walking. To experiment with more detail choose a new --output directory; allowed levels 0–7. No credentials or TLS bypass required. If downloading fails, acquire the exact NOAA file elsewhere and use --source. An existing output is not overwritten.

Format: 6 packed files per level, filename L00_px.bin etc. At level L, each face has 2^L tiles per axis. Tile (i,j) begins at byte offset (j * 2^L + i) * 4356; samples are 33x33 row-major signed little-endian int32 decimetres, including both edges, no-data -2147483648. The face projection matches SurfaceCoordinates. Same-face neighbors, shared cube-edge directions and aligned parent/child vertices use the same source sample. Longitude wraps periodically, poles use longitude zero and nearest available source row. Bilinear source resampling is independent of the runtime triangle interpolator. Missing corners are explicitly encoded, not substituted with sea level.

Manifest lists format, body, revision, datum, source SHA256, pack sizes and hashes, missing sample counts and attribution. The revision identifies the supplied file and resampling algorithm, not a verified NOAA checksum. The importer validates shape, geographic CRS and affine transform; it does not independently authenticate the source file. Output is staged outside the checkout and published on successful conversion. These packs are not yet loaded by the server or client. The original arrival DEM and generated assets remain unchanged. No new deployment, data downloads, terrain collision, land/water inference or global movement is introduced. Future reader must validate manifest, bound cache and I/O outside simulation ticks; provider/client seam and datum conversion remain pending.

## 2026-12-03 — ETOPO compound CRS compatibility

- Owner downloaded the 444 MiB NOAA source but the metadata gate rejected it before conversion. NOAA documents horizontal EPSG:4326 and vertical EPSG:3855; the importer now accepts their compound EPSG:9518 in addition to plain EPSG:4326. The exact local metadata has not yet been inspected, so the suspected CRS mismatch is not confirmed. Raster band count, dimensions and affine geometry checks remain strict; errors now report actual CRS, dimensions, transform and bounds. Added metadata self-test for both valid CRSs and invalid CRS/shape/transform. No changes to tile format, datum, existing assets or runtime. Real import and repository tests remain pending.

## 2026-12-03 — Verified coarse terrain pack snapshot

- Owner reported the corrected importer self-test and real NOAA import succeeded: 8,190 tiles, 36 packs, 35,675,640 raw bytes, zero no-data samples; revision etopo2022-v1-60s-cube-bilinear-v1-9d27d4b8ea8e76977e2988bca667d7c8fa68b927355feffcddd6b4875a7fd08e.
- Added Core.World.TerrainPacks and SpaceNovaWeb.TerrainPackLoader. The explicit loader uses existing Jason, validates complete manifests, fixed filenames, sizes and SHA256 before publishing a shared immutable binary snapshot. Hard 64 MiB raw payload budget; levels above 5 exceed it and are refused. Lookup slices verified binaries by tile offset without disk or network I/O; no per-pilot copy intended. This is a coarse dataset snapshot, not the future high-resolution dynamic tile cache. No automatic startup integration, route, rendering, collision, migration or new dependency.
- Three Core tests authored for offsets, pure lookup after file deletion, bad coordinates, corruption, missing pack, invalid manifests and budget. Tests and mix precommit not executed here; local real pack load and manual playthrough pending. Next: verify pack samples on owner machine, then connect supervised shared snapshot and bounded tile delivery to client. Preserve all local Copernicus/Mara assets.

### Explicit real pack smoke test

From the umbrella root, after compiling:

    mix run --no-start -e '
      {:ok, store} = SpaceNovaWeb.TerrainPackLoader.open(Path.expand("~/.cache/spacenova/terrain/etopo2022-l5"))
      IO.inspect({store.max_level, store.bytes, map_size(store.packs)}, label: "pack snapshot")
      for {name, lat, lon} <- [{"Arrival", 45.0, -110.0}, {"Ottawa", 45.42, -75.70}, {"Pacific", 0.0, -150.0}] do
        {:ok, address} = Core.Universe.SurfaceCoordinates.from_lat_lon("earth", lat, lon)
        IO.inspect(Core.World.TerrainPacks.sample(store, address, 5), label: name)
      end
    '

These samples are coarse EGM2008 elevations; negative bathymetry is not a water classification. This command does not start Phoenix or modify the arrival region.

## 2026-12-03 — Optional supervised coarse terrain delivery

- Owner verified actual pack snapshot {5, 35675640, 36}, EGM2008 arrival 2383.21 m, Ottawa 69.24 m, Everest 6215.92 m and Pacific -4449.71 m. Coarse interpolation is not summit-grade elevation or walking collision.
- Added optional SpaceNovaWeb.TerrainStore supervisor child, enabled via SPACENOVA_TERRAIN_PACK_DIR (ignored in test). Failed load logs and leaves terrain disabled without preventing ordinary gameplay. The existing authenticated WorldChannel terrain_tiles request provides info or version-checked batches of up to eight explicit public Earth tile keys, base64 encoding, 500 ms per-channel rate limit and no runtime disk access. Public elevation queries grant no movement permissions. Rate limit is per channel, not a production per-account/global egress quota; before public deployment add shared rate limits and measure load. Client renderer not wired; no automatic proximity selection yet.
- Three Web tests authored for disabled store, encoding, stale/invalid/oversized/duplicate requests. New tests, channel integration, Mix precommit and live client delivery not verified here. No asset, migration or movement boundary changes. Next: exercise supervised store with actual packs, test channel transport and build Three.js spherical mesh and bounded visual cache.

### Opt-in server delivery smoke test

    SPACENOVA_TERRAIN_PACK_DIR="$HOME/.cache/spacenova/terrain/etopo2022-l5" iex -S mix phx.server

In IEx:

    {:ok, info} = SpaceNovaWeb.TerrainStore.request(%{"op" => "info"})
    IO.inspect(info)
    {:ok, result} = SpaceNovaWeb.TerrainStore.request(%{"op" => "tiles", "revision" => info.revision, "keys" => [["pz", 5, 0, 21]]})
    IO.inspect(byte_size(Base.decode64!(hd(result.tiles).samples)))

Expected 4356 bytes. The same payload is accepted by the authenticated world channel's terrain_tiles event (with a 500 ms per-channel cooldown). No renderer or walking changes yet.

## 2026-12-03 — Client spherical terrain geometry foundation

- Owner verified the running TerrainStore request returns 4,356 decoded bytes. This is a direct GenServer smoke test, not yet a native channel/playtest. Added planetary_terrain.mjs: validated little-endian tile decode, shared triangle sampler, cube-sphere vertex projection, camera-relative east/up/south frame, outward triangle winding and Three.js BufferGeometry adapter. Same-level seam vertices use the same projection; radial normals are approximate. Treat EGM2008 elevation as radial offset for visual preview only until datum policy is implemented.
- Added conservative radius query (levels 0–5, explicit tile budget) and bounded revision-scoped LRU for decoded samples (default 64 entries, max 512). No network scheduler, active GPU mesh pool, mixed-LOD stitching, land/water classification, collision integration or live scene changes. Existing local terrain and all generated assets remain untouched.
- Five Node tests authored for signed decoding/interpolation, shared tile/face seams, local frames and outward winding, radius bounds and LRU revision/batch behavior. Tests not executed here; user verification pending. Next: wire channel request scheduling and render a visual-only terrain preview before surface movement integration.

## 2026-12-03 — Native Earth terrain preview and request scheduler

- Owner reported all 644 JS tests pass, including all five spherical terrain tests. Existing module-type and animation binding warnings are nonfatal and outside scope.
- Added serial TerrainTileStream using existing authenticated world channel; info validation, max eight tiles per server-advertised batch, 550 ms spacing, stale revision/key rejection, cancel on close/region change and bounded 64-tile cache. Native Earth arrival HUD has opt-in Earth terrain preview with six root-face globe tiles or L5 arrival-region radius query (250 km, budget 64). Separate static WebGL preview, elevation-only colors, no movement authority or change to local terrain. Meshes disposed on mode switch/close; separate renderer disposed on close. No new routes/dependencies, automatic ground streaming, mixed-LOD seams, geographic water mask, collision or SBS changes.
- Four Node tests authored for channel scheduling, validation, cancellation, and invalid batches; no live native preview or repository test execution here. Manual native build/preview and channel delivery verification pending. Next: verify preview and decide high-resolution terrain provider/ground mesh integration; coarse terrain cannot substitute for local DEM walking collision.

Run node --test apps/spacenova_web/assets/js/game/terrain_tile_stream_test.mjs and the full npm suite. Start Phoenix with SPACENOVA_TERRAIN_PACK_DIR set, rebuild native assets using the existing release/dev workflow, land at Earth arrival and open Earth terrain preview below the current-area status. Select Globe then Arrival region; confirm status shows delivered tile count, close and return to orbit. Preview is separate from gameplay and does not grant traversal.
