# Compiled world assets

SpaceNova consumes compiled AI3D environments; source models and geographic generation belong in AI3D. Install local development archives under `assets/systems/<system>/<body>/zones/<zone>/revisions/<revision>/<zone>.eqg`. Binary archives are not tracked by default. The first candidate is `assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg`.

Verify the installed archive:

    node scripts/inspect-eqg.mjs assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg continental_gateway

The static profile is PFS version 0x20000, EQGT v2 and EQGZ v1, with diffuse PNGs, bounded zlib blocks and the exact AI3D compiler shader subset. Coordinates are metres, east/north/up on disk and east/up/south in Three.js. The inspector validates structural references and texture headers; it does not certify image decoding, collision, gameplay interactions, rendering or publication. SHA-256 is computed from the installed archive, not from a hardcoded digest. The renderer, asset distribution and manifest registry, authoritative collision, interactive objects, zone admission and removal of legacy generation are subsequent work. No fallback should exist after production cutover.

## Prepare a development zone candidate

From the repository root, run:

    node scripts/prepare-zone.mjs sol earth continental_gateway 0001 sol:surface:earth:arrival_site

This derives a bounded 64 m spatial index from the solid (flag 65536) triangles in the exact EQG and writes `collision.bin` plus `manifest.json` next to the archive. Both assets are SHA-256 bound; the SNC1 index embeds the archive digest. Existing differing output is never overwritten; use a new revision for changed content. The manifest is deliberately marked candidate, not published. Server loader `SpaceNova.World.CompiledZone.load/5` verifies hashes before exposing the immutable collision index. `Core.World.CompiledCollision.support_heights/5` returns triangle-interpolated support heights inside an explicit vertical band; vertical or overly steep faces are excluded from support queries. This is not a movement solver: roofs and floors can both be candidates, and swept wall collision, doors, spawn certification and server-controlled publication still need authored metadata and validation. Alpha/permeable faces are excluded, which is not sufficient to establish all collision semantics. The live game is unchanged.

Inspect with `mix run --no-start` from the umbrella root, loading the candidate once and calling support_heights at local arrival coordinates (0,8). Do not commit generated assets. This transitional development compiler will move to AI3D's release pipeline before final cutover.

## Local compiled gameplay commissioning (development only)

Start from the repository root with the prepared revision and a local development database. Stop the old development server/client first. Use a test pilot, not a production account or persistent production database.

    SPACENOVA_EQG_ASSETS="$PWD/assets" SPACENOVA_EARTH_STRUCTURES=0 mix phx.server

In another terminal from the root:

    SPACENOVA_EQG_DEV=1 npm run --prefix clients/tauri dev

Select the local server (127.0.0.1:4000) in the desktop launcher. Board the Earth shuttle. The server verifies archive/collision hashes and both spawn/return points before commissioning. The local desktop stages only the candidate archive in explicit dev mode; its SHA-256 must match the server-announced terrain identity before walking is enabled. The compiled scene uses the authoritative local elevation without the legacy floor offset. An initial 120 m square around the settlement is available for conservative single-level movement (solid triangle support and swept expanded bounding boxes). No terrain generation is used for commissioned movement/rendering. There is no claim of full 16 km traversability, exact capsule collision, authored door motion, remote delivery or production admission. The test uses the existing orbital shuttle/attendant workflow. Client mismatch is gated by the desktop renderer, not a server-authenticated readiness handshake. The legacy path remains outside this explicitly commissioned dev mode, and production is unchanged. Development-only staged files are not intended for redistribution. SBS/helmet parity is not validated.

## Client-led movement for commissioned desktop zones

The local desktop builds a 4 m spatial index from the verified EQG solid triangles in the central 120 m test footprint. The camera reads local movement each display frame; the legacy network snapshot interpolation is used only while the local scene is unavailable. Mouse look is local immediately. The authenticated station_walk channel accepts the compiled_pose_v1 mode only for the commissioned Earth avatar, using sequenced short swept paths, server-clock distance credit, and collision revalidation. Normal acknowledgments never reposition the local camera; rejected paths return an authoritative correction. One batch is in flight at a time; queued samples are bounded and timeout pauses movement until reconnect. This is deliberately a conservative single-level swept-box profile, not general capsule physics. The server still owns accepted multiplayer positions and all interactions. Both server and client must be restarted with the development commissioning flags above. Watch the EQG diagnostic overlay for client-led, accepted batches and correction count.

## Installed desktop content (local-first client)

The first required Earth content revision is `eqg:a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae`.
The new launcher requires this archive before opening the game or signing in.
Use **Install / repair Earth EQG** and select the original
`assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg`.
The native importer verifies SHA-256, copies it into the application's
platform-specific local data directory under
`world-assets/<sha256>/continental_gateway.eqg`, and retains the file across
client updates. A corrupt or different source cannot replace a verified file.
The local development staging flag is no longer needed by the new desktop
renderer; the same installed archive is used for both the current hosted
revision and a matching local server.

Play and direct game/login startup verify the required revision. At zone
entry, the renderer requests only the exact announced digest from local
native IPC, verifies it again, and builds its local scene. There is no HTTP
download fallback. The server still validates collision and multiplayer
state. The previous v0.4.0 server delivery endpoint remains for older clients
and the current deployment health check; it is not used by the new renderer.

This first content catalog is pinned to one known Earth revision. Automatic
distribution of authorized content packs, server-advertised startup catalogs,
multiple zones, and retiring the legacy HTTP endpoint require follow-up work.
Do not commit proprietary EQG archives to Git. Before distributing a content
pack to other players, confirm the underlying asset licenses permit it.
