# Groundside exterior and renewable resources

## Portable research and construction projector (first slice)

Craft the Basic Research Bench and carry it into the Earth settlement; open Inventory → Technology to perform foundation engineering, followed by Basic masonry. Foundation research consumes 2 scrap metal and 1 branch; masonry consumes 3 granite total. The bench deploys for the interaction only and is powered by the salvaged cell in its craft recipe. Craft and equip the Construction Projector and a charged pack. The selected handheld projector is visible in first person even before acquiring masonry, with a HUD explanation. Equipping in primary or secondary automatically selects that slot; switch with 1/2. With researched masonry, press B to cycle the designs and LMB/RT to open the projection (or select a design via the item's inventory actions). A subsequent left click checks the survey; Escape cancels. Walk/turn to move the hologram, use Shift + wheel or click Rotate to change piece yaw and click Check placement to validate the conservative envelope with the server. Green indicates a valid local candidate with enough granite; red indicates blockage or insufficient granite. A separate confirmation builds a valid piece inside your own claim.

**Pilot progression:** The HUD's Progression button opens the Technology / Skills tabs. Successful polymer, power-pack and cutter crafting record practice in chemistry, energy systems and mechanical engineering; a completed powered deposit cut records mining practice. Only newly settled receipts count; failures and replays do not. This does not alter item availability, skill competency or research. Existing starter hand recipes are still ungated. See [Skill progression](SKILL_PROGRESSION.md) and [Technology graph](TECHNOLOGY_GRAPH.md).

Development increment, 2026-12-16. The verified Continental Gateway EQG remains the collision source. Both client and server expand the bounded exterior query region from ±60 m to ±256 m, with slope support and triangle clipping. This is a maximum query extent, not a guarantee of supported terrain at every coordinate. Actual archive geometry, slopes, obstacles and edges remain authoritative; no fabricated ground beyond it. Indoor multi-level traversal, full planet streaming and new land-claim footprints remain separate work.

Starter resource generations use existing durable per-pilot grant receipts. The first generation is 0; subsequent generations are keyed by the previous receipt ID. An old client request cannot collect a replacement generation. Existing one-shot receipts are recognized and their nodes become available after the same 60-second cooldown. There is no inventory accrual while disconnected. Other pilots retain independent depletion in this first playtest. Resource values, respawn cooldown and outer candidate sites are provisional; shared depletion and regional ecology are later decisions. Four rings of candidate field nodes are filtered by real ground and local clearance; their actual accessibility requires a playtest. Client snapshots reconcile every three seconds without relogging.

Legacy equipment placement retains the original settlement profile. Claims and masonry use the regional rules below. No new quests, power effects or crafting changes are introduced.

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

- Loose granite yields one unit by hand every 120 seconds. A completed cutter cycle yields 12 granite or two iron ore, depending on the deposit. Both deposit types regenerate after 300 seconds. A granite haul weighs 6 kg, occupies 2.4 L and pays for two 2 m foundation blocks. A deterministic quarter of remaining rocky-cell candidates become loose granite; new loose-stone IDs do not rewrite historical deposit receipts. Positions and existing archive/sidecar remain unchanged. Larger boulders are local provisional render meshes, not new solid world collision.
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

Run `CI=true mix ecto.migrate` before restarting. The expansion migration keeps
the console and all existing structures in place. It adds three cells per
side around eligible plots. Claims touching a settlement setback or crossing
the zone boundary at the new size keep their original 10 × 10 m area.
Two existing claims whose expanded squares would touch or overlap both keep
their original size. The migration makes this choice once. Each cell still
requires terrain support and clear space when building.

The projector displays the saved dimensions. The centre is cell 6,6 on
an 11 × 11 grid and cell 3,3 on a retained 5 × 5 grid. Saved coordinates
are relative to the console, so existing tiles keep their identifiers.
The larger area reserves land only. Vegetation clears under built footprints.

The full 22 × 22 m plot must fit inside the 16 km Gateway region, with both
centre coordinates between −7,989 and +7,989 m. The old 256 m cutoff is gone.
The server checks all 529 ground samples and blocks plots that touch another
claim, equipment or a settlement reserve. The pilot can build only within
their own plot. The land envelope itself never blocks movement.

The Gateway equipment area extends 60 m on each axis. A 15 m setback keeps
the existing ±75 m exclusion, including the graded outskirts. A claim centre
must therefore be more than 86 m from the origin on at least one axis.
Before opening an area for claims, register the rectangles of existing or
planned NPC sites in `Core.World.Territory` under `@settlements`. The server
adds the setback and sends the resulting rectangles in
`territory_protected_bounds`. Only the Gateway is registered so far. Check
existing saves for conflicts before adding a reserve to an occupied region,
as restoration also checks zoning. The projector identifies the blocker and
gives a direction and distance to clear an overlapping boundary.

The kit is crafted from three scrap metal, one copper wire, one basic polymer
and one salvaged energy cell. With a charged power pack, select the equipped
Construction Projector and an owned kit automatically opens the preview if
the pilot has no claim. The full 22 × 22 m ground projection follows sampled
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

### Granite building set

Run `CI=true mix ecto.migrate` before restarting the development server.
Existing single-block foundation receipts remain valid. The new claim
`pieces` map persists storey, socket, design, turn, access rise and request key.
The server derives dimensions, position, material cost, support and collision.
Other pilots receive the geometry through the periodic equipment snapshot.

Equip a charged pack and Construction Projector. After Basic masonry research,
choose a group in the equipped projector's inventory actions or cycle designs
with B. During construction the bottom row shows nearby researched designs
in a loop. Wheel down or B advances right. Wheel up or Shift+B moves left.
With the cursor free, click an icon or arrow to select. The highlighted piece
shows the granite price for the selected storey. For foundations the upper panel includes all
blocks needed to reach the floor. Switching pieces resets placement approval.
Shift + wheel rotates pieces in quarter turns. Ctrl + wheel adjusts the first
foundation height. Claim previews still use plain wheel for 15° rotation.
Aim at a cell, press LMB/RT to check and press again to build.
Escape cancels. Stand clear of the piece and within 4 m of its centre.

| Group | Designs | Attachment |
| --- | --- | --- |
| Foundations | Granite foundation | Centre first, then shared edges |
| Walls | Wall, half wall, slit wall, railing | One per shared edge |
| Openings | Doorway, wide passage, window | Wall edge |
| Supports | Column, pillar | Cell centre away from the console |
| Floors | Square, triangular, round | One decorative finish on a foundation or deck |
| Roofs | Flat, pitched, sloped, corner, pyramid | Direct support or a span between supported cells |
| Floors | Reinforced deck | Occupies the ceiling slot and carries the next storey |
| Access | Storey stairs | Open stairwell facing a reinforced landing |
| Access | Stairs, ramp | Empty adjoining cell with the high end facing a built tile |

Installed pieces and foundations share a tiled granite surface with recessed
mortar. The owned claim outline follows the selected Construction Projector.
Switch to the cutter to hide the outline. All pieces retain collision.

New and existing doorways start open. Exit placement, face your doorway
from either side within 2.5 m and press E or R3. Only the owner can change
its state. Step clear before closing. An occupied opening stays open.
The server saves the open flag in the existing piece record and restores
collision from that flag. Other pilots see changes on their next equipment
snapshot. Wide passages stay open. Windows and railings block movement.

A roof snaps 2.4 m above the walking plane. Look up from inside to target
the ceiling or aim at the foundation from outside. A full wall, opening,
pillar or column supports its cell. A continuous row or column of foundations
between two such supports can carry the interior roof tiles too. Removing
a required support or breaking the span is blocked. Pilots can build and
remove roofs overhead. Only a **Reinforced deck** can support another storey.

### Building an eight-storey tower

The projector follows the storey you stand on. Each rise is 2.56 m. The eighth
floor sits 17.92 m above the foundation, leaving room for walls and a roof
inside the 22 m outline. Finish the eighth storey with an ordinary roof.

For a repeatable staircase, start with a **2 × 3** foundation beside the console.
Leave one three-cell row for a return walkway. In the other row, use the middle
cell for the stairs and the ends for landings.

1. Build full walls along the outside of the two long sides, leaving the
   stairwell and the path between rows clear. Each landing needs support.
2. Look up and place reinforced decks over both landings and the three
   walkway cells. Leave the cell over the stairs open.
3. Stand on the lower landing. Aim at the middle cell and select **Storey
   stairs**. Rotate with Shift + wheel until the high end faces the far deck.
   Survey with LMB or RT, then press again to build.
4. Walk up, follow the return walkway to the starting side and repeat.
   Stack flights in the same direction. Use X to remove a conflicting roof
   from below before fitting a deck. Keep a route down for other pilots.

| Connection | Granite per deck | Granite per flight |
| --- | ---: | ---: |
| 1 to 2 | 8 | 10 |
| 2 to 3 | 10 | 12 |
| 3 to 4 | 12 | 14 |
| 4 to 5 | 14 | 16 |
| 5 to 6 | 16 | 18 |
| 6 to 7 | 18 | 20 |
| 7 to 8 | 20 | 22 |

Five decks and one flight per rise cost **602 granite** over seven rises,
before foundations, supports and finishing pieces. Demolition refunds the
storey price. A support stays locked until dependent pieces are removed.
The first time you reach the eighth deck in a play session, the HUD marks
the climb.

### Hillside construction and clearing

The 22 × 22 m territory contains 121 square 2 m cells. The console can span
up to 1.25 m of relief beneath its box and at the interaction point. It stays
level at the high side with a footing below. Ground still needs walkable
support, and each foundation has its own height limits. The first foundation
snaps below the console and replaces the footing. Ctrl+scroll
adjusts the first top in 10 cm steps from 5 cm to 1.95 m above the highest
sample. Keep the bottom embedded. A 30 cm step is the normal limit onto a
foundation. Leave a free cell inside the claim for stairs or a ramp if needed.
These connect terrain to a top up to 2 m higher. Turn the high end toward
the raised foundation and keep the approach clear of rising terrain.

Each downhill extension fills the gap with one to three 2 m cubes at six
granite each. A cell must share an edge with an existing tile. All tops
remain level. Excessive drops, steep relief, buried tops, obstructed sites,
unsupported pieces and duplicate placements are rejected.

Only installed consoles, foundations and access pieces clear their footprints.
Gateway tree trunks and their matching crossed planes, plus nearby intersecting
resource nodes, disappear together with their collision. Static scenery remains
protected. The server retains the verified original collision data to identify
added trunks in the regional cells around construction. The client caches
up to eight decoded regional cells and updates trees by footprint. No zone
files change. Following demolition, a vacated area recovers
on an equipment snapshot after 60 seconds with pilots clear. Rebuilding keeps
the area clear. This grace period is in memory and ends on server restart.
Harvest cooldowns still apply.

### Demolition and playtest

Press X, target a piece, check the displayed refund and press LMB/RT again
to confirm. Remove the roof before its last support, then clear the pieces
and any access ramp before removing their foundations. Keep the remaining
grid connected to its centre. Remove the console last to recover its kit.
Refunds and receipt retirement share the inventory transaction.

Pending desktop check — scroll through all 22 icons in both directions,
confirm the highlighted piece matches the projection, try rotation and lift,
then switch tools to check the row and boundary disappear. Check the stone
finish in sunlight, close the door from both sides, test occupancy with a
second pilot and verify the saved state after reconnecting. Fit a centre
roof tile between two perimeter walls while standing underneath it.

Pending live check with two clients — check the protected edge hint, then
go beyond 256 m and use a wooded slope. Confirm the console sits level, raise the
centre by 50 cm, add a downhill neighbour, fit a doorway and roof there,
then approach via stairs. Check walking through the opening and collision with
the piers. Reconnect, check both clients see the same pieces, demolish and
move away to verify regrowth. Check that an untouched neighbouring tree
stays visible and solid throughout.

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
