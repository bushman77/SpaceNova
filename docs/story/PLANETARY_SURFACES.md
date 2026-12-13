# SpaceNova — Planetary surface architecture

**Revision:** 0.1 · 2026-12-03  
**Status:** Owner requires a genuinely massive Earth and surface access from the Earth Forward Refinery. Planet-wide addressing, a planned port anchor and the passenger checkpoint contract are implemented in Core. Terrain generation, persistence writer, simulation and passenger boarding are not yet live.

> **Later implementation update — 2026-12-03:** The first development shuttle is implemented in code: direct free outbound/return transfer, one active playable avatar, separate versioned surface pose within the existing berth checkpoint, and a 16 km square flat outdoor arrival region with local tile pooling. No full spherical terrain streaming, transit phase/cinematic, new migration or production commissioning. The earlier plan below is retained as design context; the latest milestone supersedes statements that boarding is unavailable. See ROADMAP.md for remaining gates and limitations.

Related: [Planetary transit](PLANETARY_TRANSIT.md) · [Forward refinery](FORWARD_REFINERY_BASE.md) · [Research and technology](RESEARCH_AND_TECHNOLOGY.md).

## 1. Scale is not loaded world size

Earth uses the existing 6,371 km mean reference radius. Its sphere covers approximately 510 million km², including oceans. Do not shrink this to a station-sized planar map. Ground coordinates use metres independently of the compressed orbital gameplay kilometres. A planet's full coordinate extent is distinct from its populated, authored and currently playable terrain.

Core.Universe.SurfaceCoordinates projects six cube faces onto a sphere. Each face is subdivided into 16,384 by 16,384 addressable cells (level 14), for 1,610,612,736 possible cell addresses per solid body. These are potential addresses, not allocated objects, database rows, GenServers or finished terrain. Cell dimensions vary by projection and planet radius; do not advertise them as equal-area 1 km squares. Future quadtree levels can aggregate or refine this addressing without changing permanent entity identity. Exact cube-edge ownership and neighbour traversal must be implemented before seam-crossing gameplay. Geographic poles and the antimeridian are normalized by the geographic encoder.

A surface address consists of body_id, face, integer i/j indices, within-cell fractions s/t, and height_m relative to the reference sphere. Conversion to body-centred Cartesian metres and local east/up/north metre offsets is implemented. Absolute body-fixed coordinates must not be used as float32 Three.js vertices. Rebase near the local camera and retain durable planetary addresses independently. North maps to negative local Z if using the existing camera convention. The local tangent offset is not a long-distance geodesic or a navigation route.

## 2. Chunk streaming and data authority (proposed)

- Generate/load terrain near active pilots, not the whole planet. Use a quadtree with coarse distant terrain, progressively detailed nearby geometry and bounded client caches. Do not create one process or database record for every potential cell.
- Use shared deterministic terrain versions or authored elevation tiles. Render and collision must consume the same version and datum; never trust client terrain or height claims. Terrain seams, neighbour sampling, water, walkable slopes, collision, origin rebasing, boundary migration and memory budgets require tests.
- Earth should eventually have recognizable geography if suitable elevation/coastline data is adopted. Procedural fictional terrain must be labeled as such, not described as accurate real-world reconstruction. Content licenses and attribution must be reviewed before importing external datasets.
- Sparse persistence: store pilot addresses, altered terrain, authored settlements, placed structures, ownership and resource changes; do not materialize empty terrain tiles. Separate visual detail from authoritative interaction rules. Region supervision must be bounded and support multiple nearby players sharing simulation.
- Terrain addressing is not access permission, land ownership or research entitlement. Oceans, restricted areas and dangerous environments have their own future policies. Gas/ice giants cannot acquire solid surface maps through this catalog.
- Long-distance ground/air transport and vehicles become necessary at true planetary scale. No free teleport or planet-wide personal construction rights are introduced.

## 3. Earth arrival site

Core.Universe.SurfaceRegions registers sol:surface:earth:arrival_site as a planned endpoint, with a provisional fictional port anchor at latitude 45° N, longitude 110° W and reference-sphere height zero. This is a development assumption, not approved settlement lore, real measured terrain elevation or a promise to recreate that geographic location. An initial content radius of 8 km is a proposal for the first port and surroundings, not the size or permanent limit of Earth.

Core.Universe.SurfaceTransit resolves the endpoint against the region catalog and still rejects boarding. First playable region should include shuttle pad, return terminal, outdoor terrain and a walkable facility. The first taxi should be free in both directions. The route is not commissioned until destination, movement, durable transfer, return and recovery are tested.

## 4. Passenger persistence

Core.World.PassengerCheckpoint validates a version-1 JSON-compatible record containing player identity, exact ship instance, voyage number, trip ID, route identity/revision, origin station, destination region, transit phase and optional surface address. Outbound travel has no ground address; surface and return phases retain the last ground address on the correct body. The codec is independent of orbital pose and does not establish that the ship is owned, the destination is ready or the address is walkable. It does not authorize any action, create trips, or write rows.

A later implementation must persist the passenger record transactionally, establish a single authoritative playable presence, reconcile after restart and block launch, movement, station services and remote ship modifications while the pilot is on the surface or in transit. Preserve the orbital ship checkpoint and all inventory/condition. Resume the pilot where they actually are. Validate return terminal range and return to the original berth. Reject duplicate and forged transfer commands. The personal-ship exclusion sphere, existing docking/launch and death mechanics remain unchanged.

## 5. Delivery gates

1. Planet-wide coordinates, planned destination and versioned passenger record (this milestone).
2. Durable passenger lifecycle and integrated authorization/recovery (not implemented).
3. Streamed terrain vertical slice: shared height samples, local frames, bounded chunk cache, first arrival site, collision and server-controlled walking (not implemented).
4. Free outbound and return shuttle with actual destination loading and reconnect (not implemented).
5. Expand content and transport; integrate research, missions, freight and construction.

Six Core tests authored: four coordinate tests (all faces, edge/corner conversion, poles/antimeridian, metric local offset/roundtrip and rejection) and two checkpoint tests. Existing closed-route behavior retained. Mix/Elixir unavailable in the editing environment; no test execution or live verification claimed. No schema migrations, scene, runtime trip, client change or deployment in this milestone. User's previous Earth refinery playtest was positive; do not confuse that result with surface verification.

## 2026-12-03 — Vertical mouse look in on-foot environments (quest_engine)

- Owner verified the initial Earth arrival scene and reported that station/ground mouse look only turns horizontally. Shared walking controls now send bounded yaw and pitch increments, with ordinary non-inverted mouse direction, reset on release/pointer-lock loss, and server pitch clamped to ±89 degrees. Station and surface cameras interpolate pitch; the local ship cabin retains pitch across movement frames. Ground movement remains yaw-only. Old saved poses without pitch remain valid; pitch is stored when present. No new database migration or changes to ship flight or planetary collision.
- Added one Core unit test and two JavaScript tests; extended the Earth passenger integration test and existing SBS camera assertion. Headset head tracking composition remains unchanged; LAN relay changes are outside this fix (docked viewer uses existing Phoenix path). Owner previously confirmed all prototype tests passed, Earth arrival rendered and VR connected, but the new look changes still require testing. Mix/Elixir and complete checkout unavailable in editing environment; new tests and mix precommit not executed. Desktop/VR manual vertical look, movement and reconnect verification pending.


## 2026-12-03 — Elevated Earth terrain and procedural forest (quest_engine)

- Owner confirmed vertical mouse look works. Earth arrival site now uses fictional procedural elevation revision 2, preserving the existing 16 km square walkable bounds, orbital berth, shuttle and local X/Z checkpoints. Core.World.EarthTerrain and the mirrored JS sampler interpolate the same 10 m triangular height grid. A 140 m square flat area protects the arrival terminal; foothills blend into ridges reaching roughly 260 m above the local pad datum. Server walking rejects substeps above an 80% grade per movement axis and publishes derived elevation; desktop surface camera and remote pilot models follow the height field. Existing character/eye-height scale is retained. No migration or change to planetary collision, flight, or station geometry.
- Replaced the flat terrain plane with up to 49 recycled 500 m tiles (50 by 50 quads each, up to 245,000 terrain triangles). Global grid samples, consistent diagonal and edge normals/colors make neighboring tiles coincide. Only newly visible tile slots are regenerated; fog hides the unloaded horizon within the region. Height/slope-based vertex colors and deterministic instanced conifers enrich the landscape; vegetation remains decorative, with no collision, harvesting or resource authority. Low-power viewers cap the tree instances at 1,000; actual mobile/desktop GPU and frame-time performance is not yet measured. Explicitly dispose instance buffers on departure.
- This is procedural test geography, not Copernicus data or actual Rocky Mountains. No global spherical tile streaming, multiresolution LOD, async mesh worker, elevation dataset import, terrain physics/gravity, realistic scale calibration, or complete outdoor HUD. Surface elevation is derived, not persisted independently; old ground checkpoints keep their local horizontal coordinates. Future imported DEM revisions must handle changed slopes/positions. Existing instantaneous passenger checkpoint mechanism is unchanged.
- Added two Core tests and three JS tests: numeric height fixtures on both sides, steep-step denial, mesh diagonal/edge/normals/colors consistency, and deterministic vegetation away from landing pad. Fixture calculations were checked numerically; no repository test suite, Mix precommit, renderer run or manual verification executed in this environment. Owner should run mix test, mix precommit, web JS suite and desktop/SBS surface playthrough, including hills, terrain tile crossing, logout/reconnect, return shuttle and station regression.


## 2026-12-03 — Copernicus elevation importer (quest_engine)

- Owner approved moving from fictional terrain to geographic elevation after confirming hills and forests rendered. Added scripts/import_earth_dem.py, paired Core/client elevation payloads, shared signed-decimetre grid interpolation, level-pad grading, terrain fingerprints, client mismatch warning and walking gate, and source attribution. The original region, taxi, saved horizontal poses and authoritative terrain-grade rules remain unchanged. See [EARTH_DEM_IMPORT.md](docs/story/EARTH_DEM_IMPORT.md).
- Default remains procedural revision 2 until the local import succeeds; imported revision 3 uses four public Copernicus GLO-30 tiles near 45° N, 110° W. No real source data committed: editing environment DNS failed. Synthetic four-tile reprojection/encoding check passed; one Core and two JS tests added, old procedural fixtures isolated from imported terrain. Full repository tests, mix precommit and real DEM playtest not run. No migration, global streaming, LOD, real vegetation data or production rollout. Generated files are tracked build inputs: stop server/client, regenerate both and rebuild together; mismatches require regeneration. Existing surface pilots retain horizontal coordinates but walkability must be checked against new elevations.


## 2026-12-03 — Globe-wide traversal foundation (quest_engine)

- Owner confirmed real Copernicus terrain loads and requested a fully traversable Earth with radius-limited rendering instead of a bounded 16 km square. Core.Universe.SurfaceCoordinates now supports great-circle displacements in metres, reference-sphere distances, and conservative spherical-cap quadtree queries across all six cube faces with explicit tile budgets. Tile selection is independent of the size of the planet. Four Core tests cover crossing cube-face seams, the antimeridian and a pole, radius coverage, coarser levels, and budget/invalid-input rejection.
- This is a pure coordinate and tile-selection foundation, not yet live movement or terrain streaming. The existing EarthArrival room bounds, imported DEM, shuttle, local checkpoints and renderer are intentionally unchanged. Do not remove the local bounds while the local DEM clamps its samples at the edge. No edits to locally generated elevation payloads, no schema change and no new download.
- Proposed next vertical slice: versioned global terrain provider using NOAA ETOPO 2022 as coarse land/ocean coverage, refine land with Copernicus tiles on demand, use a shared vertical datum and explicit missing-data/coastline policy. Persist canonical planetary address and heading (including transport across changing tangent frames), migrate existing local checkpoints with the actual region projection, preserve the arrival site as authored content, then connect server movement and Three.js camera-relative tiles with a bounded cache and seam-safe LOD. Server simulation and visual radius are independent; use suitable ground/water/air modes. No claims of global walkability until integrated and tested. Mix and full checkout unavailable; new tests and mix precommit not run. Owner reported previous real DEM import/test success; new milestone verification pending.

