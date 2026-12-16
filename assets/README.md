# SpaceNova compiled world assets

AI3D Studio owns world authoring and export. SpaceNova consumes compiled content and validates its identity, renders the local scene and owns authoritative multiplayer collision and gameplay. This directory is for development/commissioning inputs, not the future distribution repository.

## Current state

Continental Gateway is the first compiled Earth zone. A static EQG renderer, bounded local collision and server-validated movement are implemented. The current launcher intentionally cannot launch gameplay until the future published-content gate is implemented. **There is no manual import, active download, published catalog or automatic Git LFS integration yet.**

The previously commissioned candidate and deployed v0.4.0 assets are preserved. The older HTTP archive endpoint remains for older clients and deployment health checks; the current native renderer does not use it as a download fallback.

## Local candidates

Keep authorized, untracked development content under:

```text
assets/systems/<system>/<body>/zones/<zone>/revisions/<revision>/
  <zone>.eqg
  collision.bin
  manifest.json
```

The first candidate lives at `assets/systems/sol/earth/zones/continental_gateway/revisions/0001/`. To inspect an existing EQG and generate its server collision index and candidate manifest from the repository root:

```bash
node scripts/inspect-eqg.mjs assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg continental_gateway
node scripts/prepare-zone.mjs sol earth continental_gateway 0001 sol:surface:earth:arrival_site
./scripts/spacenova world-check
```

The inspector checks the static PFS 0x20000 / EQGT v2 / EQGZ v1 profile, material references, texture headers and bounded compressed blocks. The preparation helper produces the SNC1 64 m collision index using solid triangles (flag 65536) and a candidate manifest with archive and collision SHA-256 identities. It refuses to overwrite differing output; changed content requires a new revision. Neither command publishes anything or establishes that content is licensed for redistribution.

`SpaceNova.World.CompiledZone.load/5` validates the candidate. `Core.World.CompiledSurface` commissions its verified identity. `SPACENOVA_EQG_ASSETS` points a development server at the local candidate root. The current commissioning code is pinned to SOL / Earth / Continental Gateway revision 0001. Production packaging has its own verified compiled-world path; do not run deployment commands just to test a candidate.

## Local rendering and movement contract

The renderer reads the exact server-announced EQG identity from local native IPC. Native storage uses the platform application-local data directory under `world-assets/<sha256>/continental_gateway.eqg`. The read/check commands validate lowercase SHA-256, size and archive bytes; the old picker and write IPC command were removed. There is no current user-facing installation mechanism.

Compiled movement uses a 4 m local index over the central 120 m commissioned footprint, local camera prediction and bounded, sequenced paths accepted by the authoritative server. The server checks time/distance credit and collision, and rejected movement returns a correction. The archive can depict a much larger area, but that is not certification of unrestricted movement, dynamic doors, general capsule physics, or full SBS parity. Legacy procedural content outside this commissioned scope remains separate.

## Next: AI3D publishing and asset distribution (planned)

1. Prove a named Git LFS publishing source in AI3D Studio.
2. Export an authorized asset and publish an immutable revision with its catalog entry, exact size and SHA-256.
3. Independently retrieve and verify the published data, including a second revision.
4. Implement SpaceNova's catalog/download/install path, actual progress reporting, and readiness checks before enabling Play.
5. Align server-announced revisions and client assets; test upgrades and failures before production use.

This is a planned contract, not an existing storage service or final catalog schema. Do not commit proprietary archives, source rasters, credentials or private keys; confirm all contributing asset licenses permit distribution before publishing. Application/server packages remain separate from game-content releases.

[Desktop client](../clients/tauri/README.md) · [Earth design](../docs/story/planets/earth/README.md) · [Historical commissioning notes](https://github.com/bushman77/SpaceNova/blob/45a84a93f530de2b6606a23468ed12ec84870618/assets/README.md)

## Retired placeholder artwork

The original SVG game-object sprites and their unused graphics catalog are removed. Preserve interface and navigation graphics, existing character GLBs and the galaxy image. Replacement gameplay models should be authored in AI3D Studio and delivered through the planned verified content catalog. Existing procedural 3D geometry remains a separate migration task; this cleanup does not enable Play, publish assets or alter collision/gameplay.

## Local equipment candidates

Standalone equipment is independent of planet EQG archives. Keep each
unpublished revision under `assets/equipment/<game-asset-key>/revisions/<revision>/`.
Copy the exported GLB and its matching `.asset.json` together, preserving
the exact exported basenames. The game key is a separate logical identity:
`territorial-claim/revisions/0001/equipment-bea685fa.glb` can use source ID
`equipment-bea685fa` without changing the manifest. Exactly one manifest
is allowed per revision. These local candidate files are ignored by Git.

From the umbrella root:
```sh
MIX_ENV=test mix run --no-start scripts/check-equipment.exs assets territorial-claim 0001
```

`SpaceNova.World.EquipmentAsset.load/3` checks the export schema, source
identity, byte count, SHA-256, GLB v2 container, self-contained resources,
collision box and interaction point. It reports whether a UV-mapped
base-colour texture is referenced in the GLB metadata. It does not fully
decode geometry or textures, check the source design digest against an
unavailable design, or certify artwork scale, licenses or world placement.
The exported collision box is used as authored; the initial claim uses the
1 m cube from the supplied manifest, not an inferred pedestal size.

This is a read-only local candidate loader, not client asset distribution,
a published catalog, a runtime entity or a land claim. No new admission
path or game-specific exporter is introduced. Normal builds do not include
these files. The next integration must bind a verified revision to a
game-owned object definition and renderer, with server-owned placement
and collision validation.

## Local equipment placement preview

After the Elixir candidate check succeeds and local Continental Gateway
revision 0001 is present, run:

```sh
python3 scripts/preview-equipment.py territorial-claim 0001
```

Open http://127.0.0.1:8765/ in a browser. Uses the existing web asset npm
dependencies (run `npm ci --prefix apps/spacenova_web/assets` if missing).
The loopback-only server stages verified copies in a temporary directory,
not in the installed client or release tree. Ctrl+C removes the staging
directory. The real EQG and textured GLB load through existing Three.js
modules. A fixed pilot marker at the commissioned spawn (0, 8), four-metre
reach ring, translucent model, rotate control and temporary copies exercise
the candidate placement geometry. Green interaction ring is not a claim.
No server connection, actual inventory settlement, persisted objects,
territorial boundaries or gameplay admission. The preview's advisory
checks do not substitute for authoritative placement, and terrain sampling
has the same limited flat-area assumptions as the server foundation.

## Native inventory placement preview (development)

The in-game personal inventory now offers **Preview placement** for an
owned item with an explicitly configured binding. The server supplies
the pinned descriptor, and the native client reads only
`equipment-assets/<sha256>/model.glb` in its application-local data
directory. Both native and JS readers verify the digest. This is not a
download or installation API. For the current manually verified Linux
development asset only, after checking its hash, a developer can stage it:

```sh
sha=0dff4a25701e56256de5189836bb931dc3d47546b543294a36e351b9822d5aec
source=assets/equipment/territorial-claim/revisions/0001/equipment-bea685fa.glb
printf '%s  %s\n' "$sha" "$source" | sha256sum -c - &&
  install -D -m 644 "$source" "${XDG_DATA_HOME:-$HOME/.local/share}/game.sbs.space/equipment-assets/$sha/model.glb"
```

The new native binary, a configured inventory binding and genuinely
owned item, and a loaded compiled Earth surface are required. The
launcher still requires published-content readiness and is NOT unlocked
by staging a candidate. The ghost follows the player's heading 2.5 m
ahead; rotation is independent, the outline reflects local terrain
checks, and Check placement asks the authoritative server for a survey.
No placement is confirmed or item consumed by this interface.

## Explicit local equipment playtest

For an intentional desktop-only development run, start a loopback-only local server from the repository root (CI=true suppresses the headset TLS listener; no production use):

```sh
CI=true SPACENOVA_LOOPBACK_ONLY=1 mix ecto.migrate
CI=true SPACENOVA_LOOPBACK_ONLY=1 SPACENOVA_LOCAL_PLAYTEST=1 SPACENOVA_EQG_ASSETS="$PWD/assets" iex -S mix phx.server
```

In that IEx console, explicitly provision one preview fixture to an existing local pilot:

```elixir
Code.require_file("scripts/dev-equipment.exs")
SpaceNova.DevEquipmentPlaytest.provision("your_local_username")
```

In another terminal at the repository root, run `bash scripts/dev-equipment-client.sh`. It verifies the two known candidate digests and stages copies under ignored `tmp/local-equipment-playtest`, not the release client data directory. Select the exact `http://127.0.0.1:4000` origin. A native debug build with the explicit flag will expose Local dev playtest only if both assets verify. The normal published gate still rejects release builds and remote origins. Login, reach Earth surface, open inventory and select Preview placement. Only survey is available; no live settlement. The fixture is explicit and persists in the local dev database, with its catalog binding installed in the running server. Use a separate local test pilot. No live player position is altered. New workflow not yet manually tested.

## Content patcher v1 (supersedes local copy readiness above)

The launcher now requests `/game-content/v1/manifest.json` from the selected official HTTPS or loopback server. It downloads missing/corrupt immutable assets at `/game-content/v1/<kind>/<sha256>`, verifies exact size and SHA-256, installs under the existing native data directories and enables Play only after verification. Manifest schema `spacenova.content.v1` contains `assets` entries of `kind` (`world` or `equipment`), `sha256` and `bytes`. One commissioned world is required. The server requires an explicit operator-installed `SPACENOVA_CONTENT_ROOT` with `manifest.json` and `<kind>/<sha256>` files; it checks world identity and coverage of restored equipment. No arbitrary URLs or paths in catalog. HTTPS authenticates the server, not an independently signed manifest. No remote content has been published. For local testing only:

```sh
python3 scripts/stage-dev-content.py
CI=true SPACENOVA_LOOPBACK_ONLY=1 SPACENOVA_LOCAL_PLAYTEST=1 SPACENOVA_EQG_ASSETS="$PWD/assets" SPACENOVA_CONTENT_ROOT="$PWD/tmp/dev-content" iex -S mix phx.server
```

Then run `bash scripts/dev-equipment-client.sh` in a separate terminal, select `http://127.0.0.1:4000`. The script no longer copies assets into native storage. Existing verified cache entries are reused. To observe cold downloads use a new XDG data directory or move aside the old isolated test cache, never the installed production cache. Git LFS publishing remains separate; operator must approve licenses before any remote release. v1 has no range resume, delta compression, custom SOCKS support or automatic catalog publishing. Regression and end-to-end validation pending.

## Direct GitHub release distribution (supersedes Phoenix content patcher transport)

AI3D published `bushman77/SpaceNova-assets` release `content-v0.1.0` with the commissioned Earth EQG and territorial claim GLB. The desktop patcher now downloads the manifest and digest-named release attachments from GitHub directly. It pins the release tag and manifest SHA-256 `b3b5dabf52bc00e64340369bfb16e0661cd62a118241d5b06386c529c446b9ce`, allows only bounded HTTPS redirects to known GitHub release asset hosts, and keeps the existing native digest-addressed cache and verification gate. Both loopback and official server selections use this same release. Phoenix's existing content endpoints remain for compatibility with older clients, but the new launcher does not call them. Server-side collision and authoritative game state remain separate. No custom SOCKS proxy integration in this increment; system proxy behavior applies. Manifest retrieval must succeed even when all assets are cached. The pinned release must be coordinated with commissioned server revisions; dynamic per-server catalog negotiation is not implemented.

Local groundside playtest, with the existing commissioned server-side candidate:

```sh
CI=true SPACENOVA_LOOPBACK_ONLY=1 SPACENOVA_LOCAL_PLAYTEST=1 SPACENOVA_EQG_ASSETS="$PWD/assets" mix phx.server
```

In a second terminal, run `bash scripts/dev-equipment-client.sh` for an isolated native cache and choose the loopback server. No `SPACENOVA_CONTENT_ROOT` or local staging helper is required. Live download, login and gathering acceptance are pending. Do not deploy or publish new client binaries until regression and live testing pass.
