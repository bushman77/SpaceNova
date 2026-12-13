# Earth architectural material and prop setup

Continental Gateway realism pass 1. Powered by Poly Haven (CC0):
- [Concrete Pavement](https://polyhaven.com/a/concrete_pavement) — `concrete`
- [Asphalt Floor](https://polyhaven.com/a/asphalt_floor) — `asphalt`
- [Corrugated Iron](https://polyhaven.com/a/corrugated_iron) — `corrugated_iron`, prepared for the later exterior pass
- [Utility Box 01](https://polyhaven.com/a/utility_box_01) — prepared, deliberately not placed in this pass
- [License](https://polyhaven.com/license)

Unlike the terrain pack, this pipeline never downloads anything. It reads the four archives the owner already holds locally and is read-only with respect to them; no other archive in the source directory is read, extracted, modified or deleted.

## Runbook

Run from the repository root with Python 3.10+ and Blender 4.1+ on PATH:

```sh
python3 scripts/inspect_earth_architecture_sources.py
python3 scripts/prepare_earth_architecture_assets.py
python3 scripts/setup_earth_architecture_materials.py
mix assets.build
node clients/tauri/scripts/build-native-assets.mjs
```

Windows: use `python` instead of `python3`. `--source-dir` defaults to `~/Downloads`; `--cache-dir` defaults to `~/.cache/spacenova/architecture-sources`. `--asset NAME` restricts a run to one archive, and `--resolution 512|1k|2k` selects the output size (1K by default; the 4K sources are kept in the cache untouched so a different resolution never needs the archives again). `--jpeg-quality` controls base-colour compression and `--data-quality` the linear maps, which default to a higher quality.

Offline, with no Blender and no archives present:

```sh
python3 scripts/inspect_earth_architecture_sources.py --check
python3 scripts/prepare_earth_architecture_assets.py --check
python3 scripts/setup_earth_architecture_materials.py --check
```

`--check` reports missing or corrupt assets honestly and never fabricates a pass. `setup_earth_architecture_materials.py --clear` restores the empty module and the flat fallback materials.

## What the pipeline does

`inspect_earth_architecture_sources.py` extracts each archive once into a SHA-256 addressed cache, rejecting unsafe members (traversal, absolute paths, symlinks, duplicate casefolded names) through the same guard the tree pipeline uses, then reports the texture maps, Blender materials, image colour spaces, mesh geometry, UV maps and missing texture references actually present. The archive layout is observed, not assumed: every `.blend` found is reported and the shallowest is selected deterministically.

`prepare_earth_architecture_assets.py` drives Blender in background mode with `--factory-startup --disable-autoexec`, scales the largest source map per role to the requested square resolution, and exports the utility box as a self-contained GLB. Base colour is written as JPEG in sRGB; normal, roughness, ambient occlusion and metalness are written as linear `Non-Color` data, also as JPEG but at a higher quality, with output pinned to 8 bits per channel. This matches what the existing terrain pack already ships for its own `nor_gl` maps. Writing float EXR normals as PNG instead produced 16-bit files of 5.5 to 6.0 MiB per 1K map — roughly 8 MiB each once base64 encoded into a bundle already near 30 MiB — for surfaces that are tiled and weathered. OpenGL (`nor_gl`) normals are required and DirectX normals are rejected rather than silently misused. Displacement and packed ARM maps are reported and set aside: the pad and walls are flat geometry and parallax is out of scope.

The manifest records source page, archive SHA-256 and size, selected source filename and width, per-output SHA-256, byte size, pixel dimensions read back from the file's own header, format, colour space, triangle count and the exact conversion settings. Dimensions are verified from the written bytes so a silent export failure cannot ship a 4K map inside a 1K budget. The utility box is scaled like a material source so the GLB embeds game-sized textures, but its maps are not written out separately because they ship inside the model; its embedded images are forced to JPEG, since letting the exporter keep PNG sources as PNG produced a 6.3 MiB prop. The GLB is validated with the existing shared rules: no decoder-dependent extensions, no skins or animations, no external buffer or image URIs, everything embedded, plus a 6000 triangle and 3 MiB site-prop budget. The per-map allowance is 3 MiB at 1K and scales with area, so a deliberate 2K run is not rejected as implausible while the 24 MiB pack budget stays the real guard.

`setup_earth_architecture_materials.py` re-verifies every checksum against the manifest and embeds the maps as base64 data URIs in `apps/spacenova_web/assets/js/game/earth_architecture_data.mjs`. That module is already compiled into the Phoenix, Tauri desktop and phone SBS bundles by the existing esbuild tasks, so packaging needs no new asset path and there is no runtime call to Poly Haven or any external CDN. Processed maps stay in the cache; neither the archives, the 4K sources nor the generated payload are committed. The checked-in module is `null`, which intentionally preserves the flat fallback materials.

## Client surfaces

`earth_architecture_materials.mjs` loads one texture set per scene and shares it across every mesh that uses a surface. Tiling comes from world-scaled geometry UVs rather than per-mesh texture copies, so the same concrete serves the 84 m pad, a walkway and a building approach at a believable slab scale without duplicating GPU memory. World metres per repeat: concrete 4, asphalt 6, corrugated iron 2.5. A regression test asserts these stay in step with the Python pipeline.

Fallback is per surface and non-fatal. A missing, partial or corrupt pack is not an error: a surface is promoted only once its own base colour decodes, otherwise it keeps the flat colour the site shipped with, and all geometry, signage, terrain and return transport still render. Low power loads base colour only and drops metalness. Every texture created by a scene is disposed on scene exit, including loads still in flight, and the installer owns its materials rather than handing them to the host arrays, which would dispose them twice.

## Landing pad treatment

`surface_pad_art.mjs` is a pure function of the pad constants, so browser, desktop and SBS clients derive byte-identical placement with no server round trip and no RNG. It emits slab seams on a 12 m bay spacing, a restrained painted perimeter, directional guidance toward the two public building approaches, passenger safety markings around the return terminal canopy, a painted settlement designation, an asphalt-surfaced freight service lane meeting the existing restricted apron, and low-profile edge markers.

Every part is a flush decal in its own vertical band, so no two coplanar decals share a top plane and nothing exceeds 0.19 units of relief above the pad — well under a step, so none of it reads as an obstacle in the walkable arrival and return route. The 84 × 84 footprint, the 0.12 slab thickness and the authoritative terrain elevation are unchanged, and no collision shape, route permission, terrain sample or solid prop is introduced. Repeated dressing that shares a role and exact dimensions is drawn as one instanced mesh, which takes the pad's 70 decals down to 18 draw calls. Low power keeps the identical layout and only thins the repeated dressing.

The site approach parts the existing `surfaceSitePlan` already derives from the authoritative structure boxes now resolve to these surfaces too: pedestrian paving reads as concrete, the restricted freight apron as asphalt.

## Observed source contents

From the owner's run on Blender 4.1.1, all four archives inspected and converted.

| Asset | Maps present | Set aside |
| --- | --- | --- |
| concrete_pavement | albedo, normal (`nor_gl`), roughness | displacement |
| asphalt_floor | albedo, normal (`nor_gl`), roughness | displacement |
| corrugated_iron | albedo, normal (`nor_gl`), roughness, metalness | displacement |
| utility_box_01 | albedo, normal (`nor_gl`), roughness, metalness | — |

**None of the four ships an ambient occlusion map**, which is why AO is optional rather than required. Only `corrugated_iron` and `utility_box_01` ship metalness. Every source map is 4096 × 4096; normal, roughness and metalness arrive as float EXR and base colour as JPEG. No DirectX normal was encountered, and displacement was set aside in every case.

Two benign entries appear in the inspection reports and are not material gaps. `graffiti_shelter_1k.hdr` is the preview scene's lighting HDRI, referenced by the blend but absent from the archive; the report now labels it as a preview asset rather than a missing map. `Viewer Node` and `Render Result` are internal Blender datablocks with no pixels and no colour space; they are excluded from role selection. The material archives also contain preview sphere and plane meshes, which are irrelevant because material mode exports no geometry.

## Measured output

1K, base colour at quality 92 and linear maps at 95:

| Asset | Output |
| --- | --- |
| concrete_pavement | 3 maps, 992,308 bytes |
| asphalt_floor | 3 maps, 1,311,629 bytes |
| corrugated_iron | 4 maps, 737,418 bytes |
| utility_box_01 | 4,404 triangles, 750,484 byte GLB |

Embedded into the client: 3 surfaces, 3,041,355 bytes of maps. The utility box is prepared but not embedded, because only material surfaces enter the module. Measured bundle effect: `app.js` 29.9 → 33.8 MB, `native_game.js` 29.6 → 33.5 MB, `helmet_gateway.js` 29.1 → 33.0 MB, so about +3.9 MB each, consistent with base64 overhead on 3.04 MB. esbuild's size warning was already present before this pass. If that growth needs trimming the levers are `--jpeg-quality`, `--data-quality` and `--resolution 512`; the 4K sources stay cached, so re-running costs nothing.

## Verification status

Executed in the editing environment: 729 JS tests pass (705 before this pass, 24 added) and 36 Python pipeline tests pass. Archive extraction, SHA-256 cache addressing, role classification, the driver-to-Blender-script argument contracts and the whole offline `--check` and embedding path were exercised against synthetic fixture archives and a fixture pack.

Verified on the owner's machine: the full pipeline runs end to end. All four archives extract, classify and convert; Blender 4.1.1 writes every expected map; the manifest validates; the module is generated; and `mix assets.build` and the native and SBS bundles all rebuild. Draco is present in that Blender build and stayed off, as intended.

Not executed anywhere yet, and required before visual acceptance: `mix format`, `mix precommit`, the Phoenix server with `SPACENOVA_SCRIPTED_QUESTS=1` and `SPACENOVA_EARTH_STRUCTURES=1`, actual rendering in browser, desktop and phone SBS, and measured frame time, draw calls, triangles and VRAM. No screenshots have been taken and no GPU work has been performed, so nothing is known yet about how any of this looks. The specific risks to examine, in order: banding or mottling on the normal and roughness maps, since linear float data is now written through JPEG; whether the concrete and asphalt tile at a believable slab scale at eye height and at distance; the painted designation's orientation and legibility; and z-fighting or shimmer where decal bands meet at grazing angles.

## Exterior utility panels

One electrical control panel is mounted on each of the three facilities, derived from the authoritative commissioned walls rather than from fixed coordinates, so the placement follows the server if the layout ever moves.

| Facility | Service wall | Panel centre | Facing | Height band |
| --- | --- | --- | --- | --- |
| Shuttle terminal | North flank, 5 units in from the pad-facing east corner | X −55.00, Z −20.70 | 180°, outward −Z | 2.60 – 6.23 |
| Freight depot | Pad-facing loading wall, 14 units toward the apron from centre | X 49.30, Z −26.00 | −90°, outward −X | 2.60 – 6.23 |
| Freight inspection office | North flank, 5 units in from the pad-facing west corner | X 55.00, Z 19.30 | 180°, outward −Z | 2.60 – 6.23 |

Neither public entrance face carries a panel: the terminal's east face and the office's west face are left clear, and each panel stays more than 3 units clear of its building's six-wide door gap. The depot panel sits on the loading side as asked and clears the sealed shutter, whose half width is derived the same way the facade pass derives it, so the two can never overlap even if the wall span changes.

All three are 1.685 × 1.400 × 3.631 units, mounted at the same height, which keeps scale consistent across the site. Depth is the governing dimension: the server expands every wall by the 1.5 unit pilot radius before testing a walking step, so a panel that projects less than that occupies space the avatar already cannot enter. Each panel's full footprint sits inside that cleared band with 0.10 units to spare, measured yaw-aware so the depot's quarter-turned panel is checked across the correct axis. **No collider changes, and no route narrows.** The mounting band of 2.60 – 6.23 clears the painted plinth the facade pass draws at 0.1 – 1.9 and sits below the cladding, putting the panel around chest height against the existing avatar.

Width and height follow the source model's own proportions from that fixed depth, so fitting the prop never stretches it. The model is embedded in the same pack as the surfaces and cloned once per building, with all three clones sharing one geometry and material set that is disposed exactly once on scene exit. If the pack carries no model, or it fails to parse, each building still shows a panel built from simple geometry — the acceptance requirement holds with or without the asset.

Re-run `setup_earth_architecture_materials.py` to embed the model; a pack generated before this pass contains surfaces only and will render the stand-in panels.

## Exterior cladding and floors — follow-up

All commissioned facility wall and roof meshes now use the shared corrugated iron PBR material with physical-repeat UVs. Existing trim, glazing, signs and sealed shutter remain; industrial infill and shutter panels use the same material. All three facilities receive a concrete slab derived from matching wall foundations and roof footprints (0.06 units thick). The office's previous flat floor is replaced, not overlaid. No change to authoritative boxes, movement, closed depot access, terrain or mission state. The existing three-panel plan is retained and the GLB fit preserves imported root transforms.

The material installer neutralizes the fallback albedo tint when the actual texture decodes, uses a unity roughness multiplier when a map is present, and accepts 512 packs. Tests no longer require the locally generated pack to be empty. Pad instance buffers are explicitly disposed.

Re-run the setup script (without --check) after pulling, then rebuild the browser and native/SBS assets. No new downloads or conversions are required if the existing cached 1K manifest is valid. Verify actual GLB front orientation, the three panel positions and textured walls/floors in-game. The generated payload remains local-only; automated releases still require a separate reproducible asset distribution step. Runtime rendering and regression results pending owner verification.


## AI3D Continental Gateway local native preview

From the SpaceNova checkout:

    SPACENOVA_PREVIEW_PACK="$HOME/ai3d/outputs/architecture/game_packs/continental_gateway_game_v1" \
      npm run --prefix clients/tauri dev

Open Settings → Client tools → Preview Continental Gateway (local assets).
No Phoenix server or login is necessary. The optional dev staging pass reads
the local AI3D pack, verifies sizes and SHA-256, copies only near building GLBs
and infrastructure into ignored Tauri dist/ui, and adds the preview page.
Normal staging and prebuild do not read this environment variable. Never
publish the dev staging directory or commit the licensed models.

The preview uses the existing Earth terrain tile generator, local Three.js,
the AI3D coordinate conversion (x,y,z) to (x,z,-y), and an independent camera.
Overview, ground view, WASD, Q/E, drag-look and door animation controls are
visual only. No server geometry, NPC, quest, collision or movement is altered.
No terrain grading, far LOD switching, SBS rendering or authoritative doors
are implemented in this preview. The actual near GLBs and animation playback
must be reviewed on the owner's machine. Test:
node --test clients/tauri/tests/settlement_preview_stage.test.mjs
and mix precommit. Neither has been executed in the editing environment.


## Live native development exterior commissioning

The same local pack can replace the old development art during authenticated
Earth gameplay. Generate the server's local footprint contract (no binaries
are copied):

    PACK="$HOME/ai3d/outputs/architecture/game_packs/continental_gateway_game_v1"
    python3 scripts/prepare_ai3d_gateway.py "$PACK"
    SPACENOVA_SCRIPTED_QUESTS=1 SPACENOVA_EARTH_STRUCTURES=1 \
      SPACENOVA_AI3D_LAYOUT="$PWD/tmp/ai3d_gateway.tsv" mix phx.server

In another terminal:

    SPACENOVA_PREVIEW_PACK="$HOME/ai3d/outputs/architecture/game_packs/continental_gateway_game_v1" \
      npm run --prefix clients/tauri dev

Choose the local server and enter Earth normally. The server validates the six
footprints, graded terrain and unobstructed shuttle contact approach, then
uses full closed footprint rectangles for swept collision. The native client
matches the pack digest and bounds against the server payload before replacing
the placeholder structures and old arrival pad/canopy. The existing terrain,
vegetation, contacts, quest and travel authority stay unchanged. The camera
uses 1.7 m eye height only after art loads. A mismatched/missing local pack
retains fallback visuals rather than hiding collision. Native desktop stereo
uses the same renderer, but physical phone SBS has not been staged or tested.

This is exterior-only: the conservative collision includes protrusions and
blocks building interiors, even if some modeled openings are visible. No
runtime doors, floor-height changes, NPC scale changes, prop-level colliders,
far LOD switching, or production release. The return shuttle attendant remains
at the original origin rather than moving to the new decorative landing pad.
The server layout and licensed assets remain local, and the production flag is
disabled. Unset SPACENOVA_AI3D_LAYOUT and restart to restore the old dev layout.
Tests added for server footprint and client digest matching; run mix precommit,
the JS test and actual walking verification locally. Not run in editing environment.

### Human-scale surface characters

When matching AI3D gameplay art becomes active, procedural attendants and remote pilot figures are fitted to approximately 1.8 m and anchored to the shared Earth ground datum. Imported attendant models are scaled around their existing foot anchor. The conversion is reversible if the layout is unloaded; orbital and legacy surface figures retain their previous dimensions. Contact locations, interaction distances, movement authority and NPC identity are unchanged. Visual scale regression tests added; actual desktop/SBS visual verification and mix precommit pending.

### Human-scale walking speed

The server selects 1.6 m/s for the explicitly commissioned AI3D Earth layout only, using the authoritative layout's human-scale marker rather than client settings or coordinates. Legacy surface layouts and orbital interiors retain 14 units/s. Diagonal movement remains normalized; turning, swept collision, terrain grade checks and service interaction distances are unchanged. Restart Phoenix with the same AI3D layout path to apply. Regression coverage added in `ai3d_gateway_movement_test.exs`; tests and `mix precommit` not run in the editing environment (no Elixir), actual walking/SBS verification pending. Sprinting and human-scale collision radius are separate future changes.

### Movement playtest tuning

The first player playtest found the literal walking pace too slow. The commissioned AI3D layout now uses 3.2 m/s, twice the initial 1.6 m/s. This is a gameplay tuning choice, not a literal human walking speed. No change to orbital speed, legacy layout, diagonal normalization or collision. Updated ExUnit expectations; tests and mix precommit not run in editing environment. New speed pending manual validation.

The subsequent playtest requested a small increase. The current commissioned AI3D speed is 3.6 m/s (+12.5%); other movement contracts remain unchanged. Regression expectations updated; tests, mix precommit and manual verification pending.


### Walkable interiors commissioning (open-door test)

Re-run the local layout preparation with --interiors. Blender imports the
existing verified near GLBs, places each known door leaf at the authored open
translation, clips triangles to the walking-height band (0.23–1.85 m), and
conservatively rasterizes them into 0.15 m cells, merged into rectangles.
The v2 TSV contains private collision rectangles in addition to the six public
footprint markers. Server movement uses a 0.30 m radius only for v2 geometry;
the 3.6 m/s traversal speed is unchanged. The native client holds door leaves
at the final exported animation sample. Existing v1 TSVs remain exterior-only.

    python3 scripts/prepare_ai3d_gateway.py \
      "$HOME/ai3d/outputs/architecture/game_packs/continental_gateway_game_v1" --interiors

Restart the server with SPACENOVA_AI3D_LAYOUT pointing to the resulting TSV,
then rebuild/relaunch the native client with SPACENOVA_PREVIEW_PACK as before.
Verify all entrances, furniture, wall clearance and shuttle return manually.
No proximity-based door timing, moving-door collision, walkable floor elevation,
infrastructure colliders or phone SBS asset delivery yet. The collision is
a conservative projection of geometry, not a verified navigation mesh:
some door frames or narrow passages may need corrections after the bake.
The old public footprint markers are retained for asset matching and fallback
art; camera interpolation may snap inside these footprints. Tests added for
v2 collision parsing and open pose; no Elixir/Blender runtime tests performed
in the editing environment. Run mix format, mix precommit and the JS test locally.

### Smooth interior camera

Local dev staging copies the matching `tmp/ai3d_gateway.tsv` v2 file into the ignored native preview directory as `camera-collision.tsv`. The native art loader validates its digest, all six footprint markers and bounded wall rectangles against the server's public contract. Camera interpolation now checks these detailed rectangles at 0.30 m clearance instead of incorrectly treating the entire building as a solid wall. Missing/mismatched geometry retains the conservative footprint guard. The server is unchanged, no movement prediction or new network fields, and 3.6 m/s remains the accepted speed. For custom server layout paths, copy the same v2 file to tmp/ai3d_gateway.tsv before staging. Run the new Node regression and mix precommit; actual client/SBS verification pending.


### Automatic entrance commissioning

    python3 scripts/prepare_ai3d_gateway.py \
      "$HOME/ai3d/outputs/architecture/game_packs/continental_gateway_game_v1" \
      --automatic-doors

This writes a v3 TSV to the usual local path, with baked open-pose wall collision
and six entrance swept envelopes from existing AI3D metadata. Restart Phoenix
and Tauri using the same existing environment variables. MapServer maintains
per-map fractions, uses a duration-based approach distance, holds doors for
nearby pilots plus one second, and blocks the swept envelope until fully open.
The client samples the exported clips from replicated fractions, with no local
timer or authority. The camera uses the local v3 wall bake and current gate
rectangles; no rebuilding static art per door update. Existing v2 files retain
held-open behavior. This first pass is conservative: open-leaf colliders
remain in the static bake, entire swept door envelopes are blocked until fully
open, and per-leaf moving collision is not implemented. No production or phone
asset distribution changes. Tests added, not executed in editing environment;
actual bake, mix format/precommit, multiplayer and native/SBS verification pending.

### Door animation smoothing

Sample the exported door clips every rendered surface frame, blending from the displayed fraction to the latest server sample over the observed snapshot interval (16–120 ms). Collision remains authoritative; visual doors can lag by at most one interpolation interval. No movement tuning or server restart required. Node regression added; runtime and mix precommit pending.
