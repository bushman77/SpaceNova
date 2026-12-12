# Published surface zones — V1 foundation

Geographic cube-sphere tiles are terrain addresses, not permission to land. AI3D owns authoring and build output; the server owns playable admission and occupancy; the client loads only the approved release and dynamic state.

## Identifiers

- Region: `sol:surface:earth:arrival_site` (existing authoritative region ID).
- Parent tile at L5: `earth/pz/L5/0/21` (editor index only).
- Candidate regional footprint: local east/up/south metres, anchor 45°, -110°, x/z in [-8000,8000]. This is a proposed release footprint, not an approved playable area. Future subdivisions get distinct stable IDs.
- Authoring lifecycle: undeveloped → draft → compiled → validated → published; retired and stale never authorize new admission. A new draft must not overwrite an existing published release.

The pure ZoneAccess policy accepts only a trusted published EQG record with positive revision and valid local bounds. Its runtime registry is deliberately empty. No production release loader, client archive loader, occupancy process, or publishing mechanism is present yet. Never populate the trusted registry with client-supplied values. Future deployment must verify the immutable archive digest, versioned validation receipt, coordinate frame, bounds, spawn points, collision and dependencies before atomically selecting the active revision.

## Staging

This branch does not change the existing development behavior unless explicitly enabled with SUNRACER_ENFORCE_PUBLISHED_ZONES=1 in a non-test environment. In that mode shuttle boarding, EarthArrival's entry destination, and EarthTerrain's movement-step check deny unpublished access. Orbital return remains available. Route discovery and geography remain visible. Do not activate on the live service: no zones are published and saved-player restore, all alternative entry paths, client readiness and active revision handoff are not yet integrated. Audit these before making enforcement mandatory. Existing players in a surface room may be unable to walk under the staging gate.

Tests: from repository root, `mix test apps/core/test/core/world/zone_access_test.exs apps/core/test/core/world/zone_access_integration_test.exs`. No deploy is part of this change.
