# SpaceNova — Planetary environment architecture

Revision: 0.1 · 2026-12-03
Status: Proposed implementation design; no new runtime behavior or completed playtest.
Branch: `bushman77/planetary-environment`
Baseline inspected: `2c25c104fa71adaebddeb46483a9ee25449cc1b1`.

Related: [Planetary surfaces](PLANETARY_SURFACES.md), [Earth DEM import](EARTH_DEM_IMPORT.md), [Planetary transit](PLANETARY_TRANSIT.md).

## 1. Scope and baseline

Build a reusable solid-planet environment: continuous geographic terrain, authoritative ground and obstacle collision, deterministic vegetation, and geographically anchored settlements. Earth is the first provider, not a special-purpose engine. The owner reports successful world-map installation and barrier removal locally; the inspected remote baseline still limits EarthArrival.rooms to +/-8 km, clamps EarthDem samples to its local grid, and renders a bounded planar tile pool. Reconcile the local build with this baseline before implementation; do not discard locally generated DEM files or Mara assets. A map texture or global coordinate query is not global collision-quality elevation.

Existing reusable contracts:

- Core.Universe.SurfaceCoordinates: canonical cube-sphere addresses, great-circle advance, metric distance, local offsets, bounded tiles_within/4. Keep orbital kilometres separate from surface metres.
- Core.World.EarthTerrain and earth_terrain.mjs: matching 10 m triangulated local height samplers; EarthDem imports a 50 m sample grid. Preserve data fingerprint and arrival-pad grading.
- Core.World.StationInterior.step: bounded time, swept 0.35-unit substeps and axis sliding; current Earth walking also tests an 80% slope threshold.
- earth_surface_art.mjs: recycled 500 m render tiles (up to 49), deterministic decorative conifers and instancing. Trees are not currently authoritative obstacles.
- Core.World.PlanetaryCollision: swept orbital exclusion-sphere contact, fatal for personal ships. Do not repurpose or disable it for surface movement. Existing passenger shuttle and parked ship remain intact.

## 2. Shared terrain and spatial contract

Use the existing canonical body/face/level/i/j quadtree keys. Stable feature IDs include body and dataset/generator revision plus canonical owner tile and feature index. Query neighboring tiles (including across cube faces) for objects whose bounds overlap the requested area. Define one owner for boundary features and deduplicate results. Render LOD never changes collision or persistent entity IDs.

Introduce a provider interface (names provisional) for terrain revision, sample/height, material and coverage, plus bounded tile retrieval. A sample must explicitly distinguish valid land, water, missing data and unavailable tiles. Outside the local DEM do not clamp to edge samples. A versioned coarse global terrain source may back missing fine tiles only when explicitly declared and consistent between server and client. Normalize vertical datum and units; do not treat a surface model's vegetation/buildings as exact bare-earth ground. Preserve authored arrival site grading and safe spawn. Existing docs propose NOAA ETOPO 2022 and Copernicus GLO-30; evaluate license, datum, coverage, tile size, source resolution and distribution terms before adoption. No external dependency or dataset import is authorized by this design alone.

Persist a canonical planetary address and heading (transported across changing tangent frames); migrate local passenger checkpoints using the actual arrival projection and datum. Do not overwrite orbital ship state. Use camera-relative local geometry in Three.js to avoid float32 precision loss. Never infer physical permission to walk on water from coordinate validity.

## 3. First implementation milestone — collision and spatial foundation

Start with Earth arrival as a testable vertical slice; do not wait for worldwide vegetation or cities. If local global terrain differs from the remote baseline, integrate that provider first. Keep station interior behavior untouched.

- Make server-side surface movement a separate policy/entry point from interior room-wall movement while preserving existing walking inputs and controls.
- Resolve movement in bounded swept steps using authoritative terrain and collision data. Use an explicit avatar footprint radius; document/tune it against existing model scale. Check terrain slope, step height/ground support and water/missing-data policy. Ground height is derived from the same revision as rendering. Do not accept a client-provided collider or elevation.
- Start with static cylinders for trunks and boulders and oriented boxes for structures; swept footprint tests or sufficiently conservative continuous tests, with vertical overlap and sliding. No physics engine dependency required for this slice. Avoid tunneling, spawn overlaps and corner traps. Define deterministic recovery to the last safe pose if data is unavailable or a saved position becomes invalid; no unauthorized teleport.
- Broad phase queries only the active and swept-neighbor chunks. Narrow phase tests only returned candidates. Preload near movement boundary; refuse the unsafe move if required collision tiles are unavailable. Cache immutable tile descriptors by revision, bound memory and deduplicate simultaneous loads. Never instantiate a process/DB row for every possible cell. Avoid blocking simulation ticks on network I/O.
- Keep rendered and collidable feature descriptors in parity. Start with one fixed test obstacle and then a small deterministic set of conifers. Server descriptors can be transmitted to clients; if client generation is chosen, specify an exact portable algorithm and cross-language golden fixtures. Visual-only grass, leaves and small detail need no collision.

No personal ship atmospheric flight, jumping, swimming, vehicles, rigid-body dynamics, destruction, harvesting or PvP changes in this milestone.

## 4. Vegetation and biome content

Use versioned land-cover/biome data with elevation, slope, land/water, settlement exclusion and a deterministic seed. Evaluate candidate datasets separately before choosing. Generate vegetation on demand, with stable per-species rules and revisioned placement; no random per-client or per-frame placement. Earth forests, deserts, grasslands and tundra should be geographically plausible. Use instanced meshes, distance LOD, culling and bounded caches; low-power/SBS viewers can reduce decorative density without altering gameplay collisions. Preserve pad, roads and building exclusion zones. Persist only authored or changed features where required.

## 5. Capital cities and planetary infrastructure

Import an audited capital catalog: stable city/country IDs, display name, latitude, longitude, capital role, source/revision, attribution and canonical surface address. Define coverage (multiple official capitals, disputed cases, administrative vs constitutional seats) before importing. Contemporary geographic anchors are inspiration for fictional future SpaceNova settlements, not a claim that today's buildings survive unchanged. Evaluate Natural Earth or other licensed geographic data; verify coordinates and license before bundling. Use an authored/procedural city footprint, building blocks and street graph with terrain-aware grading, no vegetation inside roads/buildings, and consistent collision descriptors. Begin with one capital vertical slice (candidate Ottawa), then expand after owner review. No need to reconstruct every real building or populate every city at once. Keep passenger transit, economy and lore unchanged until separately designed.

The first inhabited arrival-site vertical slice is now proposed in [Continental Gateway](planets/earth/CONTINENTAL_GATEWAY.md), distinct from the candidate Ottawa capital-city milestone. Follow the [planetary civilization contract](PLANETARY_CIVILIZATION.md); exact structure locations require surveyed terrain, collision and reachable routes before authoring runtime descriptors. This design addition does not assert that global movement or production transit is commissioned.

## 6. Streaming and performance

Visual radius and simulation/collision radius are independent. Near tiles require accurate terrain and colliders; far tiles use simplified geometry only. Radius, LOD thresholds and budgets are configurable and measured, not promises. Use existing tiles_within budget failure to coarsen visual LOD or reduce radius, never to omit required collision candidates. Bounded work per tick, bounded cache bytes/entries, no synchronous remote fetch on tick. Instrument active tiles, cache hits/misses, generated instances, candidate/narrow-phase counts, movement tick time, renderer frame time and VRAM. Test desktop and SBS on existing hardware; no target frame rate claimed until measured.

## 7. Delivery sequence and acceptance

1. Baseline reconciliation: inspect local status, generated DEM pair, actual global elevation and movement code; confirm outside-arrival behavior. Record known coverage and data IDs. No new assets or source changes until understood.
2. Shared surface provider and bounded spatial collision contract; prove with fixed obstacles in the existing playable area, and fail closed on missing data. Extend globally only with verified coverage, migration and local-frame parity.
3. Deterministic collidable trees; add biome-driven vegetation after data review.
4. Capital catalog, one terrain-conforming city and static building/road collision.
5. Expand coverage, LOD and infrastructure after performance and multiplayer review.

Core tests: existing station and orbital collision regressions; blocked trunk/box, grazing/sliding, swept fast step, vertical overlap, slope/support, pad safety, missing tile, cross-tile/face and antimeridian candidate inclusion, stable IDs, cache limits, deterministic fixtures, reconnect and passenger return. Client tests: matching terrain data IDs and sampled heights, stable placement descriptors, neighbor seam/LOD consistency and bounded render pool. Integration: two pilots see identical collidable objects and cannot bypass server movement; stale client revision rejected; reconnect and shuttle return preserve valid location and parked ship. Manual: collide with a trunk/building, walk around it, cross original arrival boundary only when terrain coverage verified, check desktop/SBS and memory stability.

Run focused Core and JS suites and the repository's `mix precommit` before declaring a runtime milestone complete; update ROADMAP.md, CHANGELOG.md and architecture notes at each milestone with actual results and limitations.

Design-only review: remote source inspected; local changes, actual global traversal, tests and manual playthrough not verified. No runtime edits, schema changes, downloads, dependencies or deployment in this document commit.

## 2026-12-03 — Explicit local terrain coverage (planetary-environment)

- Owner's local grep confirmed the original 16 km footprint and local tile renderer. Added explicit EarthTerrain.sample/2 and mirrored terrainSample client contract; unsupported locations return terrain_unavailable (Core) or null (JS). Earth walking now checks both endpoints before grade evaluation; room and render extent derive from each side's local coverage constant. Retained the DEM interpolation halo and existing raw interpolation semantics for mesh normals. This is a local safety prerequisite, not global elevation, new traversal, or object collision.
- Added one Core and one JavaScript regression test for supported edges, unsupported coordinates, and zero-distance out-of-coverage walking. Tests and mix precommit not executed in the editing environment; owner verification pending. Generated DEM payloads and unrelated assets unchanged. Next: canonical-address global provider and verified data coverage, then spatial obstacle collision.

## 2026-12-03 — Canonical elevation tile sampling (planetary-environment)

- Owner reported all tests passed for explicit local coverage. Added SurfaceCoordinates.tile_position/2 and Core.World.PlanetaryTerrain.sample/5 for sparse quadtree-addressed elevation sampling. Each tile is a 33 × 33 vertex grid with shared boundary rows/columns, row-major signed little-endian int32 decimetres (4,356 bytes), no-data sentinel -2147483648, explicit revision and vertical datum, and a fixed triangle diagonal. The lookup must return already available immutable data; no runtime network access, fallback or water inference. Malformed, stale or unavailable tiles fail closed. Input pilot altitude does not change elevation.
- Four Core tests cover addressing/outer edges, both interpolation triangles, negative elevation, missing or incompatible data, and lookup across cube faces/poles/antimeridian. No real global tiles imported, no global client mesh or collision integration, no local asset changes, no boundary removal, no dependency or migration. Shared seam vertices must be generated consistently by the future offline importer; datum conversion and land/water classification remain pending. Mix and repository tests not executed in editing environment; owner verification pending.
- Next: select and verify a global coarse elevation source, build an offline tile importer and bounded store, then connect client mesh sampling and surface movement only after actual dataset coverage, seam parity and checkpoint migration are verified.

## 2026-12-03 — Offline global ETOPO pack importer (planetary-environment)

- Owner reported all canonical elevation sampler tests pass. Selected NOAA ETOPO 2022 v1 60s ice surface as coarse global relief; WGS84 horizontal, EGM2008 heights. Added offline Python importer with fixed cube-face projection, periodic bilinear source sampling, no-data encoding, immutable per-level/face binary packs and SHA256 manifest. Default levels 0–5; no source or generated pack committed. See docs/story/EARTH_GLOBAL_IMPORT.md for source, format, command, storage and limitations.
- Synthetic self-test authored for cube edges, adjacent tiles, parent-child parity, antimeridian, missing data, pack offsets and hashes. Real NOAA download, synthetic test execution, Mix/JS suites and manual playthrough not performed in this editing environment. No runtime behavior, asset, dependency, migration or movement boundary changes. Existing Copernicus arrival remains untouched. Next: verify local import and create bounded, validated pack reader; then client/server integration.

## 2026-12-03 — ETOPO compound CRS compatibility

- Owner downloaded the 444 MiB NOAA source but the metadata gate rejected it before conversion. NOAA documents horizontal EPSG:4326 and vertical EPSG:3855; the importer now accepts their compound EPSG:9518 in addition to plain EPSG:4326. The exact local metadata has not yet been inspected, so the suspected CRS mismatch is not confirmed. Raster band count, dimensions and affine geometry checks remain strict; errors now report actual CRS, dimensions, transform and bounds. Added metadata self-test for both valid CRSs and invalid CRS/shape/transform. No changes to tile format, datum, existing assets or runtime. Real import and repository tests remain pending.

## 2026-12-03 — Verified coarse terrain pack snapshot

- Owner reported the corrected importer self-test and real NOAA import succeeded: 8,190 tiles, 36 packs, 35,675,640 raw bytes, zero no-data samples; revision etopo2022-v1-60s-cube-bilinear-v1-9d27d4b8ea8e76977e2988bca667d7c8fa68b927355feffcddd6b4875a7fd08e.
- Added Core.World.TerrainPacks and SpaceNovaWeb.TerrainPackLoader. The explicit loader uses existing Jason, validates complete manifests, fixed filenames, sizes and SHA256 before publishing a shared immutable binary snapshot. Hard 64 MiB raw payload budget; levels above 5 exceed it and are refused. Lookup slices verified binaries by tile offset without disk or network I/O; no per-pilot copy intended. This is a coarse dataset snapshot, not the future high-resolution dynamic tile cache. No automatic startup integration, route, rendering, collision, migration or new dependency.
- Three Core tests authored for offsets, pure lookup after file deletion, bad coordinates, corruption, missing pack, invalid manifests and budget. Tests and mix precommit not executed here; local real pack load and manual playthrough pending. Next: verify pack samples on owner machine, then connect supervised shared snapshot and bounded tile delivery to client. Preserve all local Copernicus/Mara assets.

## 2026-12-03 — Optional supervised coarse terrain delivery

- Owner verified actual pack snapshot {5, 35675640, 36}, EGM2008 arrival 2383.21 m, Ottawa 69.24 m, Everest 6215.92 m and Pacific -4449.71 m. Coarse interpolation is not summit-grade elevation or walking collision.
- Added optional SpaceNovaWeb.TerrainStore supervisor child, enabled via SPACENOVA_TERRAIN_PACK_DIR (ignored in test). Failed load logs and leaves terrain disabled without preventing ordinary gameplay. The existing authenticated WorldChannel terrain_tiles request provides info or version-checked batches of up to eight explicit public Earth tile keys, base64 encoding, 500 ms per-channel rate limit and no runtime disk access. Public elevation queries grant no movement permissions. Rate limit is per channel, not a production per-account/global egress quota; before public deployment add shared rate limits and measure load. Client renderer not wired; no automatic proximity selection yet.
- Three Web tests authored for disabled store, encoding, stale/invalid/oversized/duplicate requests. New tests, channel integration, Mix precommit and live client delivery not verified here. No asset, migration or movement boundary changes. Next: exercise supervised store with actual packs, test channel transport and build Three.js spherical mesh and bounded visual cache.

## 2026-12-03 — Client spherical terrain geometry foundation

- Owner verified the running TerrainStore request returns 4,356 decoded bytes. This is a direct GenServer smoke test, not yet a native channel/playtest. Added planetary_terrain.mjs: validated little-endian tile decode, shared triangle sampler, cube-sphere vertex projection, camera-relative east/up/south frame, outward triangle winding and Three.js BufferGeometry adapter. Same-level seam vertices use the same projection; radial normals are approximate. Treat EGM2008 elevation as radial offset for visual preview only until datum policy is implemented.
- Added conservative radius query (levels 0–5, explicit tile budget) and bounded revision-scoped LRU for decoded samples (default 64 entries, max 512). No network scheduler, active GPU mesh pool, mixed-LOD stitching, land/water classification, collision integration or live scene changes. Existing local terrain and all generated assets remain untouched.
- Five Node tests authored for signed decoding/interpolation, shared tile/face seams, local frames and outward winding, radius bounds and LRU revision/batch behavior. Tests not executed here; user verification pending. Next: wire channel request scheduling and render a visual-only terrain preview before surface movement integration.

## 2026-12-03 — Native Earth terrain preview and request scheduler

- Owner reported all 644 JS tests pass, including all five spherical terrain tests. Existing module-type and animation binding warnings are nonfatal and outside scope.
- Added serial TerrainTileStream using existing authenticated world channel; info validation, max eight tiles per server-advertised batch, 550 ms spacing, stale revision/key rejection, cancel on close/region change and bounded 64-tile cache. Native Earth arrival HUD has opt-in Earth terrain preview with six root-face globe tiles or L5 arrival-region radius query (250 km, budget 64). Separate static WebGL preview, elevation-only colors, no movement authority or change to local terrain. Meshes disposed on mode switch/close; separate renderer disposed on close. No new routes/dependencies, automatic ground streaming, mixed-LOD seams, geographic water mask, collision or SBS changes.
- Four Node tests authored for channel scheduling, validation, cancellation, and invalid batches; no live native preview or repository test execution here. Manual native build/preview and channel delivery verification pending. Next: verify preview and decide high-resolution terrain provider/ground mesh integration; coarse terrain cannot substitute for local DEM walking collision.

## 2026-12-03 — Adjustable local planetary surface view distance

- Owner reported insufficient forward visibility on Earth. Existing surface fog was opaque at 1,450 m, camera far at 3,000, and tile pool radius three 500 m cells. Added native Earth arrival Surface view distance preference (Short 1.5 km, Medium 2.5 km default, Long 4 km), synchronized camera far/fog/ring, device-local persistence and low-power short fallback. Restore orbital/interior far 3,000 and preserve near 0.1; no server authority, terrain source, travel boundary, or orbital rendering changes.
- On-demand same-resolution terrain pool capped at 49/121/289 tiles, disposes unused geometry when range shrinks or local coverage ends. Nearby vegetation budget remains 49 tiles; distant terrain is ground only. Longer range can increase GPU/CPU load; no mixed LOD or global terrain integration. Existing 16 km square verified coverage still limits scenery near edges. No new assets or dependencies.
- Three Node tests authored for presets/coverage, preferences and clip restoration. No test suite or Mix precommit executed here; live native desktop/SBS performance and visuals require manual verification.

## 2026-12-03 — Surface compass and local relief minimap

- Added a native-only, read-only Earth surface HUD: EQ-inspired scrolling compass (15-degree ticks, cardinal/intercardinal headings, fixed center and numeric bearing), north-up player-centered 2 km-wide relief minimap, heading arrow, 500 m grid/scale, actual local east/north offsets and arrival pad marker. Uses verified server-owned pose, matching terrain fingerprint and the same local elevation sampler. No water classification or invented roads/points of interest. One cached 320-square 50 m relief raster and 10 Hz canvas draw; no extra requests or movement commands. Hide outside joined Earth surface or while Atlas open. Existing space minimap and SBS phone unchanged.
- Four Node tests authored for yaw convention/wrap, projection, surface/connection/fingerprint gates and missing relief data. No repository tests or Mix precommit executed here. Native visual placement, performance and manual surface/orbit transition require verification. No change to gameplay coverage, terrain source or collision.

## 2026-12-03 — Clickable Earth surface atlas and shuttle navigation

- Owner verified the compass/minimap visually and requested a scrollable expanded map for exploration and returning to the shuttle. Clicking the minimap opens a native modal, full 16 km local relief extent initially; drag pan, wheel cursor-anchored zoom (1–16 km span), keyboard arrows, zoom buttons, center on pilot/shuttle/full region, Escape close. Live server pose marker and heading, verified return attendant at (0,0), straight-line guide and bearing/distance (also on minimap caption). No claimed safe path or additional invented landmarks. Shares cached 50 m relief raster, no extra terrain requests.
- Opening releases walking/mouse steering, modal suppresses gameplay shortcuts and automatically closes if valid surface pose is lost or orbital atlas opens; no new movement commands or automatic travel. Four pure Node tests authored for bounds, pan/zoom and shuttle bearing. No repository suite or Mix precommit run here; native modal interaction, visual placement and input regression remain to be verified. Current map is local only, not the full globe or SBS phone.

## 2026-12-03 — Global Earth surface atlas

- Owner requested panning across the entire globe, after excessive local pan exposed blank space. Local atlas opens near pilot at 8 km span; edge margin capped at 5% per axis, full region reset retained. Added World map mode and zoom-out transition at local maximum span. Global equirectangular map wraps longitude, bounds latitude, and supports pan/zoom, approximate geographic pilot marker and shuttle; Center on me / Shuttle return to detailed local relief. Explicit mode transition, not continuous high-detail globe zoom.
- Loads 24 verified L1 ETOPO tiles using existing authenticated, serial rate-limited terrain stream shared with the temporary preview. Cached 720x360 elevation-only raster, no extra requests while panning. Cancel on local transition/close, retry on failure, channel-scoped cache. Global coverage is coarse visual geography, not a water mask or authoritative movement terrain. Local-to-global marker uses approximate spherical inverse from existing 45N/110W anchor; no change to server coverage, collision, routes, or assets.
- Updated local pan regression and authored four global map math/raster tests; no repository suite, Mix precommit or native visual test executed here. Requires configured global terrain packs at level 1 or higher.

## Proposed planetary danger model — 2026-12-04

Status: design proposal for owner review, no runtime hazard or progression changes. Earth first; reuse the contract for other bodies rather than applying Earth assumptions universally.

- **Developed areas:** Continental Gateway arrival pad, public paths, public facilities and the return shuttle are protected from ambient environmental damage and hostile random encounters in the initial commissioning phase. Restricted depot access is unchanged. Mandatory story travel must remain recoverable and must not require unaffordable protection.
- **Terrain:** first deliver server-owned warning states for steep gradients and unavailable ground. Current walking grade/coverage refusal remains authoritative. Do not infer cliffs, fall damage, water depth or safe routes from the coarse global atlas. Add actual fall/ground support and land/water behavior only once the surface movement model supports them.
- **Exposure:** regional altitude, cold, heat and weather should eventually influence exposure, visibility and equipment suitability. The highland site provides a plausible setting for changing conditions. Start with authored, deterministic local conditions; no real-world live weather dependency, new meters, damage, or universal altitude thresholds until reviewed. Shelter must be defined authoritatively; roof art alone is not proof of protection.
- **Biological and human threats:** later geographically appropriate wildlife and hostile activity, outside protected public areas; avoid arbitrary spawn attacks. Authorize creatures through a bounded server-owned encounter system, with warning, retreat and recovery. No mandatory combat added to Supply Line.
- **Other worlds:** reuse atmosphere, pressure, temperature, radiation, terrain and local protection profiles. Existing research/access gates remain intact; no new landable planets, atmospheric ship flight or blanket survival mechanics.

Proposed delivery: (1) read-only warning/telemetry from verified local terrain and authored protection zones; (2) server-owned shelter and deterministic weather/exposure preview; (3) reviewed player-health, equipment, rescue and persistent exposure contracts; (4) region-scoped wildlife and other threats. Do not use parked ship hull as passenger health. Actual damage requires an explicit owner-approved health/recovery design, warning lead time and safe return path. Reconnect cannot reset or amplify an exposure effect; offline behavior must be specified before activation. Same authoritative state presented in desktop and SBS, bounded work per simulation tick, no new dependencies or terrain datasets. Test zone boundaries, missing data, shelter, safe shuttle access, disconnect, identical multiplayer state, and preserved quest eligibility. No changes to production or current arrival coverage.

## 2026-12-04 — Continuous planetary atlas and commissioned settlement markers

- Owner requested removal of the square atlas navigation limit and settlement markers. Unified the live atlas around a single 2:1 geographic viewport, wrapping longitude, clamping at poles, cursor-anchored wheel zoom from settlement scale to whole Earth, with a single cached L1 overview and reprojected local terrain overlay. Crop raster draws at close zoom; outside verified coverage is coarse overview only. Continental Gateway appears when commissioned public facility roofs exist; close zoom displays actual roof footprints and public/restricted labels, with a settlement shortcut. Future uncommissioned settlements not advertised. Existing minimap, movement, terrain stream, quests and server authority unchanged. Global raster is still low-resolution L1; higher-resolution regional streaming and additional settlements are separate milestones. Five JS tests authored; local Node/Mix and manual verification pending.


## 2026-12-04 — Earth terrain material vertical slice

- Owner reports continuous atlas tests passed and requests higher visual quality. Added optional build-time Poly Haven CC0 1K grass/rock diffuse, OpenGL normal and roughness maps, verified against upstream size/hash metadata and cached locally. Generated module embeds bytes in both native and restricted headset bundles; no runtime internet dependency or server/proxy changes. One shared terrain material uses world-coordinate triplanar slope blending, normal perturbation, roughness and distance fade; low-power mode uses two planar diffuse maps only. Missing/failed pack retains original vertex colors. Release server/Windows/Linux build jobs prepare the material pack; local developers explicitly run the setup script. Source metadata is cached, not yet pinned to a reviewed release manifest. Three JS tests authored; actual downloads, GPU shader compilation, desktop/SBS visual/performance and full local suites not verified here. No terrain geometry, collision, movement, story, DEM, vegetation or atlas changes. WorldCover, imagery, additional materials and texture compression remain later work.


## 2026-12-04 — Geographic tree placement and distance-tier rendering

- Owner approved distance tiers and Poly Haven tree art. Added local WorldCover 2021 v200 crop importer (20 m cells, arrival AEQD, source attribution and checksum), deterministic forest-class placement, slope/settlement exclusions, pine/fir regional art heuristic. Replaced single-cone forest with instanced multi-tier geometry and nearest-first LOD budgets, position updates every 12 m and bounded tile cache. Added optional embedded optimized Poly Haven GLB import (single specimen, <=15k triangles, <=8 primitives and 8 MiB per file), self-contained parseAsync path for desktop and SBS. Without prepared models, near and medium use layered procedural geometry; far uses very low-poly geometry, not yet textured billboards. WorldCover absent uses explicit procedural preview. Species and canopy density are not verified; LANDFIRE refinement remains pending. No release workflow changes, collision or server gameplay changes. Three Node tests authored; real COG import, actual GLB optimization, shader/render performance, Node/Mix suites and manual SBS verification pending.

