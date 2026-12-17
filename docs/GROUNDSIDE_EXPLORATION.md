# Groundside exterior and renewable resources

## Portable research and construction projector (first slice)

Craft the Basic Research Bench and carry it into the Earth settlement; open Inventory → Technology to perform foundation engineering, followed by Basic masonry. Foundation research consumes 2 scrap metal and 1 branch; masonry consumes 3 granite total. The bench deploys for the interaction only and is powered by the salvaged cell in its craft recipe. Craft and equip the Construction Projector and a charged pack. The selected handheld projector is visible in first person even before acquiring masonry, with a HUD explanation. Equipping in primary or secondary automatically selects that slot; switch with 1/2. With researched masonry, press B to cycle the designs and LMB/RT to open the projection (or select a design via the item's inventory actions). A subsequent left click checks the survey; Escape cancels. Walk/turn to move the hologram, scroll or click Rotate to change yaw and click Check placement to validate the conservative envelope with the server. Green indicates a valid local candidate with enough granite; red indicates blockage or insufficient granite. This is a survey of the existing ±60 m placement domain, not permanent construction; no granite or charge is consumed and no world structure is saved. Live settlement, walkable foundations, door openings, stacking, territory and multiplayer collision are follow-up requirements.

**Pilot progression:** The HUD's Progression button opens the Technology / Skills tabs. Successful polymer, power-pack and cutter crafting record practice in chemistry, energy systems and mechanical engineering; a completed powered deposit cut records mining practice. Only newly settled receipts count; failures and replays do not. This does not alter item availability, skill competency or research. Existing starter hand recipes are still ungated. See [Skill progression](SKILL_PROGRESSION.md) and [Technology graph](TECHNOLOGY_GRAPH.md).

Development increment, 2026-12-16. The verified Continental Gateway EQG remains the collision source. Both client and server expand the bounded exterior query region from ±60 m to ±256 m, with slope support and triangle clipping. This is a maximum query extent, not a guarantee of supported terrain at every coordinate. Actual archive geometry, slopes, obstacles and edges remain authoritative; no fabricated ground beyond it. Indoor multi-level traversal, full planet streaming and new land-claim footprints remain separate work.

Starter resource generations use existing durable per-pilot grant receipts. The first generation is 0; subsequent generations are keyed by the previous receipt ID. An old client request cannot collect a replacement generation. Existing one-shot receipts are recognized and their nodes become available after the same 60-second cooldown. There is no inventory accrual while disconnected. Other pilots retain independent depletion in this first playtest. Resource values, respawn cooldown and outer candidate sites are provisional; shared depletion and regional ecology are later decisions. Four rings of candidate field nodes are filtered by real ground and local clearance; their actual accessibility requires a playtest. Client snapshots reconcile every three seconds without relogging.

Placement remains constrained to the original commissioned settlement profile. No new quests, power effects or crafting changes are introduced.

## Regional traversal increment

The commissioned exterior now permits queries throughout the original ±8,000 m regional footprint. The verified EQG remains the sole collision authority. A fine 4 m index serves the settlement; the server uses the existing SNC1 64 m cells outside it, and the client builds a matching sparse coarse index of triangle IDs. The support height band now allows elevations up to ±10 km relative to the regional datum. Actual walkability still requires solid support, slope and swept body clearance; steep terrain, absent triangles and archive edges remain impassable. No fictitious ground, no adjacent geographic tile streaming, no expansion of equipment placement permissions or resource placement in this increment. Test distant cells, raised terrain, obstacles and the former boundary before commissioning outside development.

## Gateway tree trunks

The existing published Gateway archive uses two crossed, double-sided, non-solid planes per tree. The hash-scoped compatibility adapter reconstructs their shared center and adds a vertical octagonal trunk, radius 0.35–0.70 m, height 3 m. Foliage stays permeable; no cap creates a climbable surface. Both the browser's collision mesh and offline SNC1 compilation use the same function, while the original archive remains the render source. The server requires a separate verified collision profile for this exact archive; generate it locally with:

```sh
node scripts/prepare-zone.mjs sol earth continental_gateway 0001 sol:surface:earth:arrival_site --tree-collision
````

The new files are immutable and do not overwrite the existing candidate, change archive identity, or require republishing. This compatibility profile is limited to the known archive hash. Future world exports should include authored collision proxies and explicit vegetation semantics; no other transparent materials are made solid. Restart both server and client after preparation.

## Habitat resource increment

Retire the artificial outer rings while retaining the starter tutorial cache and all historical receipts. Generate habitat candidates for the known Gateway archive with `node scripts/prepare-zone.mjs sol earth continental_gateway 0001 sol:surface:earth:arrival_site --resource-habitats`. The immutable JSON is keyed to the archive hash. Grass material with gentle slope supplies plant fibre; walkable rock material supplies granite; detected tree positions supply nearby fallen branches. A deterministic 48 m grid retains at most one candidate of each kind per cell. These are terrain/material proxies, not botanical or mineral survey data. Actual elevation, collision and reach are rechecked on the server. Only ready sites within 96 m (maximum 64, nearest first) are sent to a player. Wilderness cooldowns: fibre 60 s, branches 120 s, granite 300 s; starter caches keep their existing timing. No natural metal ore or new recipes; manufactured salvage remains in the starter area. No offline production, shared depletion, geological authenticity, or AI3D habitat authoring yet. Missing sidecar leaves only starter resources; malformed sidecar fails commissioning. No archive modification or client content download is needed.

## Settlement resource exclusion

Remove old natural tutorial nodes and exclude all loose habitat resources from the developed Gateway core (±75 m, including a conservative margin around its ±70 m terrain grading). Existing habitat files remain immutable; the server filters them at snapshot and harvest time. Move the manufactured tutorial salvage IDs and quantities to a provisional eastern perimeter yard at x=80–86 m, z=10–16 m; physical support/clearance remains mandatory. These are temporary salvage coordinates, not an authored wreck or validated industrial site. No inventory or receipt deletion, no archive re-export. Future AI3D-authored salvage areas should replace the provisional yard.

## Salvage placement refinement

The rectangular starter salvage yard is replaced by three irregular, separated perimeter debris patches. Existing grant identities and quantities are retained. Each patch is associated provisionally with nearby settlement activity; no wreckage model is present yet. The client varies resource mesh orientation and piece offsets deterministically by node identity. The interaction indicators remain unchanged. Actual terrain clearance and in-game visual inspection are still required; no archive or habitat regeneration.

## Powered cutter playtest

- Craft the existing Basic Cutter and equip the Basic Power Pack. Face granite or iron ore within 4 m and hold E or LMB for a server-timed three-second cut; release or loss of target cancels progress. Hand gathering uses E. Mineral grants and 6,000 J expenditure settle atomically with renewable receipts; packs start at 60,000 J and persist charge separately from condition. Press R inside the developed settlement core to recharge for free (provisional service, not a modeled charger).
- The existing verified habitat map is unchanged on disk. A deterministic subset of existing rock candidates within 72 m of a branch/tree habitat becomes iron ore, retaining positions without overlapping minerals. Retired granite receipts are retained. No ore refining, new campaign objective, combat weapon, remote beam replication, or AI3D held model is introduced.
- Added power, habitat, mining settlement and client aiming regressions. Executed two pure Node cutter tests and JS syntax checks successfully; existing Three.js-dependent test could not run here (dependency missing), and Elixir/Mix is unavailable. Apply the pack-charge migration, then run the focused ExUnit and Node tests and verify actual terrain/beam/recharge in the local client before considering this commissioned.

The horizontal aim cone is ±30 degrees and uses server-confirmed yaw; it is not a precise 3D raycast. Clear swept terrain steps and live surface authorization are checked at each heartbeat. A heartbeat gap over 1.5 seconds restarts cutting. The visual cutter/beam are local procedural placeholders. Existing equipped packs are initially full and each completed cut spends exactly one tenth of capacity; cancelled or failed cuts spend nothing. The first charge migration is backwards-compatible with existing item instances; apply it before running updated server code. This is development-only, not a production or tutorial unlock.

## 2026-12-16 — Primary and Secondary held equipment

- Add two persistent held-equipment slots under Character Equipment, separate from wearable Hands and the backpack. Select the Basic Cutter and equip it explicitly to Primary or Secondary; move only into a vacant compatible slot, or unequip. The surface uses keys 1 and 2 to select the active slot (session-local, defaults to Primary). Only a functional cutter in the selected slot and an equipped compatible pack can mine; changing slot or cutter instance resets extraction progress. Existing item identities and pack charge are preserved with no schema migration. No weapon or combat changes.
- Six Node inventory panel tests plus updated client syntax checks passed. Added/updated ExUnit coverage for incompatible/occupied slots, persisted moves, backpack rejection and cutter switching; Mix unavailable here. In-game layout and held-slot switching require manual verification.

Slots are server-validated against explicitly allowed per-item held slots. Old backpack cutters stay in the backpack until equipped. Each heartbeat and final inventory transaction verifies the selected slot and the cutter/pack instance identities. The current active selection is client-local; it is not a new persistent field or a ship weapon loadout.

## 2026-12-16 — Visible cutter and mineral deposit scale

- Distinguish small loose granite (one unit, hand-gathered, 120-second cooldown) from substantial granite and iron ore deposits (two units, cutter required). A deterministic quarter of remaining rocky-cell candidates become loose granite; new loose-stone IDs do not rewrite historical deposit receipts. Positions and existing archive/sidecar remain unchanged. Larger boulders are local provisional render meshes, not new solid world collision.
- Present an original metre-scale procedural cutter in the pilot's right-hand view while its slot is selected, with a charge indicator, centre reticle, progress arc and beam from its nozzle. Pitch and yaw must intersect the inner volume of a large deposit; server checks live ground, a 0.5–4 m horizontal range, an aim tolerance for pose latency, and existing swept terrain clearance. No hand-gather bypass for deposits and no cutting loose stones. Existing powered settlement, equipment slots and generation receipts remain authoritative.
- Three pure Node targeting tests and client JS syntax checks passed. ExUnit tests added for loose-versus-large resources and vertical aim; Mix and Three.js runtime dependencies unavailable here. Native visual verification, actual boulder terrain placement, SBS and headset control remain pending. No migration or habitat regeneration.

The tool and reticle are regional Three.js scene objects rather than a desktop-only SVG. They follow the local walking yaw/pitch and smoothed eye height, hide during menus or when the slot is changed, and the beam targets the visible deposit volume while cutting. They are not remotely replicated player-held models. The headset's independent head rotation does not change the server's walking aim. The large boulder render bounds are an approximation, not a new authoritative solid obstacle.

## 2026-12-16 — Continuous groundside cutter and mouse-look

- Hold either mouse button (or controller RT/RB) with a selected, powered cutter to emit a visible beam even when no mineral is under the reticle. E replaces G for targeted hand gathering or cutting. Turning, walking or sweeping the beam onto a deposit remains independent of the trigger; losing the target cancels only extraction progress, not the beam. Server-validated cutting still requires an aimed large deposit, and consumes pack energy only on completed settlement; air shots are visual in this iteration.
- Disable ship pointer navigation while walking, preserve mouse-look during a held click, and allow bounded on-canvas motion while pointer lock is pending/unavailable. Mouse release, focus loss, menus, slot switching and stale controller samples stop the relevant trigger. Ship controls are unchanged.
- 36 Node targeting, pointer navigation, walking and native controller tests passed; client syntax checks passed. Added a Three.js scene-level cutter interaction regression; Three.js and Mix are unavailable in this environment, so run the scene test and existing ExUnit suite locally. Native playtest remains necessary. No schema migration or habitat regeneration.


## 2026-12-16 — Groundside mining visual detail

- Replace faceted placeholder deposits with deterministic irregular, weathered rock geometry, distinct granite and oxidized iron-ore vertex coloration, and shared tiled albedo and bump maps. Buried bases retain the existing authored ground anchors. All textures are original, generated locally, and disposed with the loaded surface; no assets or external network dependency.
- Rebuild the selected Basic Cutter's procedural housing with rounded machined parts, ventilation, fasteners, heat-sink rings, an inset emitter, and a charge display. The beam has a narrow bright core and soft glow. A render-only mesh raycast places sparks, heat and short transient fracture lines on the visible mineral surface. A brief pool-bounded fragment/dust burst starts only on a new successful server-confirmed cut, not a duplicate receipt.
- No changes to resource identities, habitat placement, collision, aim validation, inventory, power costs, extraction duration, or input mappings. Visual effects are local; rock deformation, actual collision fragments, permanent scorch marks and final AI3D models remain separate work.
- 48 focused Node tests passed against the repository's exact Three.js r187 build, including geometry/textures, surface impact, beam, breakup, real gathering-channel callbacks, walking and controller regressions. JS syntax checks passed. Mix/precommit is unavailable here; visual rendering/native playtest was not performed (headless Chromium binary unavailable). Verify visual appearance and performance in the local client. No migration or habitat regeneration.


## 2026-12-16 — Solid mineral deposits

- Each server-issued, currently available large granite or iron-ore deposit now includes a 0.95 m horizontal collider radius. The client and MapServer use the same swept circle plus 0.30 m pilot body radius; walking and path compression cannot cross a spawned deposit, while clear tangential movement and escape from an overlapping respawn remain possible. Loose granite and other hand pickups remain passable.
- MapServer installs per-session, revision-scoped collider snapshots in the same serialized trusted callback that returns visible nodes, and removes only the matching generation after a successful cut. Snapshot refresh reinstates ready generations; transfer, restore, launch and disconnect clear the old set. This models the currently spawned/issued per-pilot nodes, not static collision for unissued habitat candidates. No per-movement inventory queries, no client-supplied colliders, no persisted collider rows, no change to resources, prices, cutting reach, power or terrain collision. Fixed circular envelopes approximate the irregular visual rock; no climbing or exact mesh collision.
- 59 focused Node tests (including the real Three.js r187 scene tests) and client syntax checks passed. Added ExUnit swept-circle and MapServer per-pilot snapshot/cut lifecycle regressions, with no Mix/Elixir runtime here to execute them or mix precommit. Native playtest and full server suite remain pending. No migration or recompilation of the zone archives.


## 2026-12-16 — Item artwork and unified interaction

- Original shaded starter-item icons replace the generic diamonds in the personal inventory, item detail and equipped slots. Unmapped items keep the category fallback. Loose resource meshes no longer have floating cyan markers or ground rings; nearby interaction prompts remain.
- E replaces G for hand gathering and targeted hold-to-cut; mouse and controller firing stay independent. E / R3 dispatch one nearby action: NPC or kiosk, then an interactable door, then a resource. R3 gathers by hand; RT/RB remain the cutter trigger. Legacy AI3D automatic entrance groups accept a server-validated nearby interaction that holds the door open without bypassing the animated collision gate. Compiled EQG doors require authored dynamic door metadata and are not made interactive by this change.
- 71 locally available focused Node tests passed, including real Three.js scene regressions, plus client syntax checks. Added a server door range/hold/collision regression; Mix/Elixir unavailable here, so ExUnit and mix precommit are pending. Verify icon presentation, E/R3 target priority and authored entrance animation in native playtest. No migration is required.

## 2026-12-16 — Bootstrap polymer crafting

- Add a stackable Basic Polymer material (100 g, 80 mL, limit 100) and an ungated personal crafting recipe: one polymer scrap plus one plant fibre produces one Basic Polymer. This is a provisional hand-reworking recipe for reclaimed polymer, not industrial synthesis; it requires no equipment, external facility, charge or research and avoids a first-power-pack dependency loop.
- The Basic Power Pack requires two Basic Polymer, three scrap metal, two copper wire and two salvaged energy cells. Raw polymer scrap cannot substitute. Existing constructed packs, cutter and improvised boots recipes, resource spawns and charge settlement are unchanged.
- Material craft outputs preserve compatible existing stack identities and record the surviving ID in the existing atomic craft receipt. Add a distinct original inventory icon. No schema migration or zone regeneration.
- 71 locally available Node tests passed; added core and persisted craft/replay tests for the complete polymer-to-pack chain. Mix/Elixir is unavailable in this environment, so the ExUnit regressions and mix precommit remain unrun. Native inventory crafting still requires manual verification.


## 2026-12-16 — Recognizable groundside salvage

- Replace generic colored pickup blocks with original deterministic Three.js models: rusted and torn steel plate, angle bracket and hollow pipe; broken non-emissive molded polymer casings with mounting holes, stiffening ribs and scuff marks; bundled copper cable with exposed strands; weathered cylindrical salvaged energy cells with terminal collars, terminals and identification bands.
- Three small tileable shared procedural weathering textures are owned by the loaded surface and disposed on surface clear. Each pickup owns and releases its meshes/materials on collection or removal. Shapes are locally ground-anchored, vary by stable node identity and remain passable hand pickups. No change to positions, quantities, reach, cooldown, inventory, crafting, power, collision or zone archives.
- 74 locally available Node tests passed, including new deterministic geometry, bounded complexity, material lifetime and collection removal regressions. Inspected an offline Blender preview exported from the actual procedural model geometry; native groundside appearance, lighting, performance and gathering still require playtest. No Elixir changes or migration; Mix is unavailable in this environment.


## 2026-12-16 — Per-instance power pack depletion display

- The authenticated personal inventory read model now includes the actual charge and capacity for each Basic Power Pack, including unequipped packs. A persisted zero-charge pack is labelled Depleted Basic Power Pack; nil charge retains the existing full initial state. Other items receive no charge metadata. This is a display name only: the catalog ID, owned instance ID, durability, cutter eligibility, recipes and energy settlement are unchanged.
- Inventory tiles and the equipped power-pack slot display per-instance charge percentages. The existing icon indicates charge level (empty red, low amber, charged green); the inspection panel displays remaining joules separately from condition. A recharge restores the regular name and charge display on the next authenticated inventory refresh. No migration.
- 76 locally available Node tests passed, including distinct empty/full icons, backpack and equipped-slot labels and inspection details. Added an ExUnit persistence/read-model regression for partial, empty, equipped, fresh and recharged packs; Mix/Elixir unavailable here, so server tests and mix precommit remain pending. In-game equip, depletion and recharge presentation require manual verification.



## Territorial Claim starter commissioning

The Gateway's protected area is the full ±75 m square; starter claims are
limited to the ±256 m local wilderness, with 5 m half-width plots. All
horizontal plot edges must clear the protected area and other plots. These
coordinates are conservative provisional Earth Arrival policy, not a global
planet-wide zoning system. The strict foundation validator still applies to
the separate console footprint. The land envelope never affects movement.
The server permits construction **surveys** only in the pilot's own plot.

The kit is crafted from three scrap metal, one copper wire, one basic polymer
and one salvaged energy cell. With a charged power pack, select the equipped
Construction Projector and an owned kit automatically opens the preview if
the pilot has no claim. The full 10 × 10 m ground projection follows sampled
terrain and stays world-aligned as the console rotates. Green means locally
valid, red means blocked; only the server may authorize placement. LMB/RT
checks the proposal and a separate press (or Confirm claim) commissions it.
Escape cancels, a deliberate press reopens, and selecting the other slot
dismisses the preview. The existing inventory preview is still available.
Move outside the Gateway, check placement, and confirm within 4 m. The
local-playtest server derives the owner, region and current surface revision;
the placement receipt, kit removal and prepared collision validation are
transactional. No client-selected owner, plot size or elevation is accepted.
The built-in pedestal is temporary art so every client can see a new claim
without a separately installed model. The earlier AI3D Territorial Claim
export remains untouched; approving that model for the commissioned envelope
is a subsequent asset task. Collision updates are serialized by the map and
polled by clients; movement remains server-authoritative. Migrate before
starting the updated server.

### First claim foundation

Once Basic masonry is researched, select the granite foundation with the
charged Construction Projector and aim near your own bare claim console.
The projection snaps to the console centre and world axes within 1.25 m of
the ordinary aim point. Check placement, then press LMB/RT again or choose
Build foundation. Six granite is consumed once. The existing 2 × 2 × 0.25 m
slab is partly embedded (top 0.15 m above the highest sampled ground) and the
console is raised onto it. The original 10 × 10 m territory is unchanged.

The existing terrain relief, clearance, reach and occupancy checks still apply.
Only the exact owned, unbuilt console may be excluded from this snapped
placement's intersection check. The authenticated server revalidates research,
projector, charge, ownership, position, materials and the complete collision
snapshot before debiting the backpack. The claim record now persists an
optional foundation top and replay key. Migrate before restarting.

Both movement implementations use the persisted slab top for walking support;
the console remains a solid obstacle. Slabs are not horizontal blocking
colliders and raw terrain is unchanged for surveys and resource spawning.

### Connected construction grid

The 10 × 10 m territory is a world-aligned five-by-five grid of 2 m cells
centred on the claim. The original centre foundation is automatically selected
until built. Afterwards, aim at the projected grid to select a cell; downward
aim intersects the terrain and horizontal aim uses the existing preview range.
Foundation rotation is locked. The cyan grid follows ground and built slab tops.
Wall and doorway previews snap to cardinal edges but remain survey-only.

A new foundation may be placed only on an unoccupied cell sharing an edge with
a built cell. The centre sets the level for the entire grid. A slab may embed
into terrain with up to 0.23 m relief, but every sampled point must fit within
the 0.25 m slab thickness and leave the top exposed. Each cell costs six granite;
the server derives the discrete cell/transform and rejects off-grid, duplicate,
disconnected, unsupported, occupied, unauthorized or out-of-reach placements.
The additional bounded cell receipts are persisted on the claim; the original
centre and owner are unchanged. The authenticated collision snapshot restores
all walkable slabs together. The tool remains in construction mode after each
successful placement. Run the new database migration before restart.

Walls and doorways, vertical stacking, resource suppression under
buildings and native multiplayer verification remain outstanding. Steep terrain
can still block a tile; no floating foundations, taxes or offline mining.

    
### Demolition mode

Equip the charged Construction Projector and press **X** (or click Demolish
in the projector panel). Aim directly at an installed granite foundation or
Territorial Claim; the targeted piece receives a red outline. LMB/RT first
checks the selected piece, then a separate press confirms the removal.
Escape or X exits; switching held slots cancels. Demolition remains open after
success. Only the authenticated owner within four metres can remove a piece.
Step clear of the target, and ensure other pilots are not standing on it.
Remove outer tiles without disconnecting the grid; remove the centre last,
then reclaim the console to release the territory. Each slab returns six
granite and a removed console returns its kit. If the inventory cannot accept
the refund, neither removal nor refund commits. The server rechecks the target
and retires its build receipt, preventing an old request from rebuilding the
removed slab. Other clients receive the normal refreshed equipment snapshot.
No migration is needed beyond the existing foundation-grid migration. Walls
and doorways do not yet settle, so there is nothing permanent to demolish there.
The client uses conservative ray/box targeting; native visual playtest remains
pending.


### Crafting interface

Open inventory and select the top-level **Crafting** tab for personal recipes.
The recipe grid uses the authenticated backpack quantities and the existing
personal-craft request/receipt protocol. Stack merging remains in Personal /
Backpack; equipment inspection is separate from crafting. Craft availability
still comes from the server's current surface context.

Crafting recipes now include a server-defined `group` (presentation metadata,
not an inventory item category or a technology prerequisite). The five starter
groups are Materials, Tools, Power, Clothing & Gear, and Field Equipment. All
lists the grouped recipes; choose a group to narrow the view. No unavailable or
unrecognized recipe is fabricated, and unknown metadata is displayed as Other.
