## 2026-12-22 — World entry and travel

- Added one loading screen for manual and remembered desktop sign-in, browser game entry, changing sectors, docking, taking the shuttle and respawning. Earth entry waits for the local map and the first equipment snapshot.
- Added tests for loading state, stale arrivals, failure recovery, native markup and a supported spawn on the installed Gateway map. All 132 focused Node tests passed. Four simulated login paths passed.
- Mix was unavailable. Pending manual checks include desktop and browser layout, paired headset mode, live shuttle and orbital travel, and recovery during a slow or failed connection.

## 2026-12-22 — Gateway interiors

- Moved the crew into the Shuttle Terminal, Freight Depot, Research Facility and Inspection Office. The four public entrances stay open on the verified EQG. The power station and habitation remain unchanged.
- All 127 focused client tests passed. A new real-archive test walks from spawn to each NPC and back and checks surrounding walls. An independent geometry comparison matched all 192 door triangles against both SNC1 collision variants. These checks cover static geometry.
- Added ExUnit checks for doorway access, shuttle fallback and the shorter talk radius. Mix was unavailable. Server execution and a manual desktop and paired SBS walkthrough with saved equipment, travel and quest turn-ins are pending.

## 2026-12-22 — Continental Gateway crew

- Added three shared procedural crew members and three sequential training assignments. The local playtest uses existing tool, power and extraction rules.
- All 78 focused client tests passed, including new range, HUD and Three.js placement tests. Inspected an isolated render of the four characters. Added ExUnit coverage for the roster, eligibility, saved progress and extraction evidence. Mix was unavailable, so ExUnit and precommit remain pending.
- Before extending the story, play the [full route](docs/GROUNDSIDE_FIRST_CRAFT.md) on the actual compiled zone with keyboard and controller. Verify all posts, reconnect during First Cut, turn in once, check the free shuttle and inspect paired SBS. These manual checks and grounded hull recovery remain pending.

## 2026-12-19 — Earth terrain in ordinary builds

- Bundled the six 1K Earth terrain maps and removed the download steps from release packaging.
- Verified the desktop and low-power materials render textured terrain in Chromium WebGL. All four terrain renderer tests and five downloader tests passed. The shared client suite passed 921 of 922, with the existing published-world assertion failing.
- A full Tauri playthrough and phone check remain pending. Mix was unavailable for precommit.

## 2026-12-18 — Category-based construction strip

- Category tabs on Z and C, a Required Materials panel with shortfall marking, a larger name block and fixed-width padded rows.
- In the desktop client, check that Z and C move between all eight categories, that the wheel still reaches every piece and drags the active tab with it, and that the Storage tab holds the crate.
- Next: right-click-and-hold to place. Then the crate prompt and transfer panel, which is what finally makes base storage usable.
- Client suite 920 of 921. Elixir not run here; the only server-side file touched was the HEEx template.

## 2026-12-18 — Base storage containers

- Server side of base storage: identity minting, provisioning at build, demolition refusal while loaded, the access seam and both channel events.
- Compile and tests not run here (no Elixir in this workspace). Automated coverage for provisioning, the demolition guard and transfer is still outstanding and lands next, after the code compiles.
- Still to do before this is playable: crate rendering, the E prompt beside the existing door prompt, and the two-pane transfer panel.
- Then the construction UI restyle: category tabs on Z and C while the Construction Projector is equipped, right-click-and-hold to place, and a required-materials panel with affordability tint.

## 2026-12-17 — Storage crate construction rules

- Core placement rules for `granite_crate` on the new `fixture` socket, with a server-minted container identity per placement. Not yet placeable or visible in the client — no verification is possible at this commit beyond the Core suite.
- Next: provision `kind: "base"` storage at build, refuse demolition while a crate holds anything, and add the owner/associate/guild access check behind one function. Then crate rendering, the E prompt and the transfer panel.
- Core tests pass (11). Server ExUnit and precommit not run here. No migration required.

## 2026-12-17 — Lossy demolition refunds

- Teardown now returns 75% of granite, so moving a wall costs material. In the desktop client, compare the recovered amount against the projector's build cost for a wall, a reinforced deck on an upper storey and a foundation tile, and confirm the preview and the confirmed removal report the same figure.
- Added `Core.World.ClaimPiece.refund/1` with unit coverage and updated the construction ExUnit expectations. ExUnit and precommit were not run here (no Elixir in this workspace). Node suite unchanged at 920 of 921. No migration required.

## 2026-12-17 — Eight-storey construction

Eight-storey construction is ready for desktop playtesting. Follow the 2 × 3 stairwell example in [Groundside exploration](docs/GROUNDSIDE_EXPLORATION.md). Check real terrain, stair visibility, controller aiming, an upstairs logout and two pilots using doors on different floors. Large, densely furnished towers still need a performance pass.

New tests cover a seven-flight ascent and descent, saved elevation, unsupported pieces, the height cap, independent doors, material charges and refunds. All 35 focused Node tests and 13 surface gathering and construction ExUnit tests passed. Full runs passed 920 of 921 Node tests and 977 of 979 ExUnit tests. The unchanged branch reproduced the published asset, research eligibility and game content controller failures. Precommit compiled, then stopped on the same 107 files flagged by the baseline formatter. Live desktop and multiplayer checks are pending.

## 2026-12-17 — Larger territorial claims

- The 11 × 11 claim grid now covers snapping, walking support, doors and demolition. Verify a migrated base in the desktop client and build out to an outer corner. Check that two close neighbours retain their original plots.
- All 132 available Node tests passed, including full-grid walking, corner snapping, retained limits and projector labels. Checked the migration selection query with ten synthetic SQLite cases. Added ExUnit coverage for expanded and retained plots. Mix was unavailable locally. ExUnit, live save migration and desktop playtesting remain pending.

## 2026-12-17 — Granite shelters

- Single-storey shelters now support closable doors and spanning roofs. Check the finish, overhead aiming, tool changes and door state with two desktop clients before expanding to upper floors.
- All 129 available Node tests passed, including overhead snapping, door collision, targeting and boundary visibility. Inspected the generated stone texture. Added server coverage for span integrity and saved door state. Mix was unavailable locally. ExUnit and desktop playtesting remain pending. No new migration or zone assets required.

## 2026-12-17 — Construction piece selector

- The bottom construction selector follows researched designs and shows the current group, name and base cost. Verify pointer lock, wheel direction, rotation and foundation lift in the desktop playtest.
- All 126 available Node tests passed. Added coverage for selection, icons, cost, delayed replies, wheel modifiers and cancellation. Reviewed the rendered SVG icons. Mix was unavailable locally and the full desktop layout and gameplay remain unverified. No migration or new zone assets required.

## 2026-12-17 — Granite cutter yield

- Each full granite deposit now supplies two standard foundation blocks. Check backpack capacity and the pace of hillside construction in the next playtest.
- All 122 available Node tests passed, including the harvest message and replay check. Updated ExUnit coverage for habitat yields, inventory settlement, retries and capacity rejection. Mix was unavailable locally. Live harvesting remains unverified. Restart the server to reload habitat quantities. No migration or zone rebuild is required.

## 2026-12-17 — Regional hillside claims

- Regional claim placement and hillside console support are implemented. The Gateway retains a 15 m setback around its equipment area. Register future NPC sites before opening their land for claims. Only the Gateway site is currently defined.
- All 122 available Node tests passed, including a 70% slope at 640 m, reserve boundaries, survey invalidation and remote trunk recovery. Added ExUnit coverage for these terrain, zoning and collision rules. Local Mix checks were unavailable. The two-client hillside playtest in docs/GROUNDSIDE_EXPLORATION.md is pending. No new migration or zone rebuild is required.

## 2026-12-17 — Granite shelter construction and hillside access

- Basic masonry now supplies 20 original designs in seven groups. Build and dismantle single-storey shelters with walk-through doorways, supported roofs and terrain-height stairs or ramps. The new claim pieces migration is required.
- First-foundation height adjustment and downhill columns keep one walking level. Each 2 m cube costs and refunds six granite. Built footprints suppress Gateway trees and resource nodes until a 60-second, occupancy-aware recovery period after removal. Pending recovery resets on server restart.
- Tested with 118 available Node tests covering preview and installed envelopes, projector confirmation, collision, walking, support, columns and regrowth. Added ExUnit coverage for structural support, placement replay, refunds and recovery. Mix, migration, ExUnit, precommit and native multiplayer checks remain unverified in this workspace because Elixir and the game runtime are unavailable. See docs/GROUNDSIDE_EXPLORATION.md for the playtest.

## 2026-12-17 — Construction projector demolition mode

- Equip a charged Construction Projector and press X (or Demolish in the projection panel). Aim at a built piece for a red highlight, press LMB/RT to check, and press again to confirm. Escape or X exits; switching held slots cancels. The mode stays open for successive removals.
- The server accepts only owned claim consoles and connected granite foundation cells within 4 m; occupied pieces, disconnected remaining slabs and a claim with any foundation are protected. Recover six granite per slab or the claim kit, subject to inventory capacity. Removal, refund and retired build receipts settle together; the complete collision snapshot is rebuilt. No migration required.
- Verified: 110 available Node tests passed (including new demolition target and confirmation regressions) and client syntax checked. Added ExUnit coverage for ownership, equipped tool, reach, occupancy, connected support, stale/replayed confirmation, recovery, old build replay and restoration. Mix/ExUnit/precommit and native playtesting remain pending because Elixir is unavailable here. Walls and doorways remain survey-only.

## 2026-12-16 — Claim-centred construction grid and connected foundations

- Construction previews display a terrain-following, world-aligned five-by-five grid of 2 × 2 m cells inside the existing 10 × 10 m claim. The bare claim automatically selects its centre foundation, and subsequent aiming selects a cell (including downward centre-screen terrain targeting); foundations do not rotate. Wall and doorway surveys snap to cardinal grid edges. Placement prompts distinguish occupied, disconnected, out-of-reach and player-obstructed cells.
- Up to 25 granite slabs may be settled, one cell at a time for six granite each. Only cells sharing an edge with an installed tile may extend the grid. The first tile establishes a level walking surface; modest terrain relief up to 0.23 m is allowed only for the embedded foundation, and additional tiles must fit the same plane without floating or burying the surface. The centre remains the only tile allowed to ignore its own pedestal. Other geometry, occupants, ownership, tool, research, power and materials still require server validation. The build mode reopens after a successful receipt for continuous placement.
- A migration stores bounded per-cell replay keys on the existing claim record. Coordinates and elevation are derived by the server; restored tiles are validated, connected, and share the established top. Movement still treats only the pedestal as solid, with the connected foundations contributing walking support. The original claim ID, ownership and centre slab are preserved.
- Verified: 108 available JavaScript tests passed, including aim/grid selection, shared-level extension, terrain support, disconnected and malformed snapshots, and movement across seams. Added ExUnit checks for connected settlement, off-grid rejection, cross-cell request-key conflicts, debit/replay and restoration. Mix migration, precommit, ExUnit and native visual/playtesting remain pending here. Requires the claim-grid migration. Walls/doorways remain previews only; base removal, vertical stacking and resource suppression remain unimplemented.

## 2026-12-16 — First walkable claim foundation

- The researched granite foundation (2 × 2 × 0.25 m, six granite) snaps world-aligned beneath the pilot's existing unbuilt Territorial Claim when the aim projection is within 1.25 m of its centre. The pedestal alone is exempted from that exact owned snap's intersection check; occupied space, insufficient support, static geometry, clearance, four-metre reach, protected land, and other equipment still block placement. The entire slab must fit in the plot. Other locations and designs remain survey-only.
- A server-authorized check and separate Build foundation confirmation settle one attached slab transactionally under the existing account and map placement locks. The migration stores its top elevation and request key on the claim; request replay is safe, additional foundations are rejected, and the original plot/console identity is preserved. The slab is partly embedded (top 0.15 m above the highest sampled ground); the console moves onto the new surface. The server and client keep the pedestal solid, treat only the slab as walking support, and allow a 0.30 m step only at that slab. Raw terrain stays independent of walking support.
- Verified: 103 available Node game tests passed, including owned snap, terrain/occupancy rejection, walking height, pedestal blocking, and separate confirmation. Added ExUnit settlement, material debit/replay, authorization and restored movement assertions; Mix migration, precommit, ExUnit and native playtesting remain pending because Elixir is unavailable here. Requires the claim-foundation migration before server restart. Further tiles, walls, stacking, removal, snapping to other pieces and resource suppression under buildings are not commissioned.

## 2026-12-16 — Projector-driven territorial footprint

- Drawing the Construction Projector with a charged pack and a Territorial Claim kit in the backpack now automatically opens its 10 × 10 m placement preview for an unclaimed pilot, before masonry research is required. Without the kit the HUD directs the player to crafting; after claiming land, the existing researched masonry selector remains available. Escape cancels, LMB/RT reopens, and switching held slots dismisses the preview.
- The original terrain-sampled translucent square uses a green or red perimeter and a short illuminated skirt, centered on the projected console. The preview is advisory and non-solid; the entire plot remains world-aligned while the console rotates. LMB/RT checks placement, and a separate press or Confirm claim commits only an approved current proposal. Existing inventory preview and authoritative transaction/policy checks are unchanged.
- Verified: 101 available Node game tests and client syntax check passed; added regressions for terrain geometry, automatic selection, blocked/claimed state, held-trigger edges and separate confirmation, plus ExUnit snapshot assertions. Mix/precommit and actual desktop terrain/collision/visual verification remain pending because Elixir is unavailable here. No migration, claim size change, permanent building settlement or AI3D asset change.

## 2026-12-16 — Crafting recipe categories

- Personal crafting now has five functional groups: Materials (Basic Polymer), Tools (Basic Cutter, Construction Projector), Power (Basic Power Pack), Clothing & Gear (four starter wearables), and Field Equipment (Basic Research Bench, Territorial Claim). The All filter presents grouped sections; individual category buttons show recipe counts and filter the grid. Empty groups are omitted, unknown or missing group metadata stays visible under Other.
- Recipe groups are explicit server-supplied presentation metadata, independent of inventory categories, crafting eligibility, ingredients, output quantities, equipment slots, and settlement. Selection survives inventory refresh and retry; no change to the existing authenticated request/receipt flow.
- Verified: 97 available Node game tests passed, including category filtering, fallback, selection persistence and craft timeout replay; added an ExUnit assertion for the server recipe mapping. Elixir/Mix and manual native layout verification remain pending; no database migration required.

## 2026-12-16 — Dedicated crafting tab

- Moved personal recipes out of the backpack into **Crafting**, a full-width top-level inventory tab beside Personal. Recipes use a responsive card grid; the selected-item inspector is hidden while crafting, and the top tab bar stays accessible when scrolling.
- Merge stacks remains in Personal / Backpack. Material availability, server-authorized crafting, request-key retries and inventory refresh semantics are unchanged. An unavailable crafting context displays an explicit message.
- Verified: 96 available Node game tests passed, including two new regressions for pane separation, inventory selection/scroll, recipe availability, mutation and timeout retry. Mix/precommit and manual native layout verification are pending; no server changes or migration required.

## 2026-12-16 — Starter Territorial Claim and protected Gateway

- Added a craftable Territorial Claim kit (3 scrap metal, 1 copper wire, 1 basic polymer, 1 salvaged energy cell). Select it in personal inventory and preview placement, check with the server, then Confirm claim. The independently authored built-in console is a placeholder for the existing AI3D GLB, not a substitute asset installation.
- The server checks an axis-aligned 10 × 10 m plot, the entire protected Gateway square (±75 m including the original settlement clearance), existing claims/equipment, sampled ground support, reach and the physical console foundation. The pilot may claim one plot within the initial ±256 m local wilderness. Claim edges cannot touch another claim or the protected settlement. The preview is green/red and the confirmed owner sees a faint boundary; only the 0.8 × 1.2 × 0.8 m console is solid.
- A new durable claim table, per-account lock and shared placement advisory lock serialize the authoritative local-playtest transaction. The kit is consumed once; the request key supports replay. Complete collision snapshots are validated before consumption, restored at startup and refreshed by clients every three seconds. Only authenticated local-playtest placement is enabled. Researched construction surveys now require the *entire* rotated conservative footprint to be inside your own claim.
- Known limits: permanent masonry, floors/doors/stacking, abandonment, expansion, other region policies, maintenance and production commissioning remain disabled. The visual boundary is a level 3 m wireframe, not a terrain-following physical wall. The provisional protected square and wilderness extent must be verified on the actual EQG before expanding; the local AI3D model is not bundled or changed.
- Verification: 94 available Node tests and client syntax checks passed; new ExUnit policy, durable transaction, overlap and ownership tests added. Elixir/Mix, migration and actual native multiplayer/terrain playtest pending on the development machine.

## 2026-12-16 — Visible held construction projector

- Selecting the Construction Projector in either held slot now renders a distinct original teal industrial first-person tool with optical lenses, a status display and pack-charge bars. New held-slot equips select that slot immediately after the authoritative acknowledgement. The model stays visible while a construction survey is active and is disposed when the surface context changes.
- The authenticated surface snapshot now includes researched construction blueprints only for a functioning equipped projector, alongside separate projector readiness (not cutter readiness). The HUD explains missing masonry research or power instead of suggesting a mining cutter. B cycles blueprints, LMB/RT opens the selected preview, scroll rotates and a subsequent LMB checks the survey; Escape cancels. E retains gathering/interaction. Input never starts a cut with a projector, and neither preview nor survey places a structure or consumes materials/charge. Permanent construction remains uncommissioned.
- Verified: 88 available Node game tests passed, including three projector visibility, pose/power and mode-isolation regressions; client JS syntax passed. Added server snapshot assertions for locked and acquired designs. Mix/ExUnit, asset build and native playtest are pending because Elixir is unavailable here.

## 2026-12-16 — Portable research bench and masonry construction projector (survey)

- Added ungated starter recipes: Basic Research Bench (3 scrap metal, 2 branches, 1 copper wire, 1 salvaged energy cell) and Construction Projector (2 scrap metal, 1 copper wire, 1 basic polymer). The projector fits either held slot and has original inventory artwork. Its survey requires an equipped charged power pack; moving the preview does not drain charge or materials.
- The portable bench is an owned kit unfolded at the authenticated grounded pilot's current position within the commissioned Earth settlement (±70 m). It uses the cell included in its recipe; it is not a persistent or shared placed facility. The Technology inspector advances one explicit material-backed step at a time, using the existing staged trial lifecycle and facility/site checks. Foundation engineering uses the reference in the bench, 2 scrap metal and 1 branch total. Basic masonry depends on foundation engineering and consumes 1 granite sample plus 2 granite for a prototype. Analysis/prototype/validation are deterministic starter interactions, not timed experiments. Account locking, material consumption, evidence, trial state and last-step discipline practice are transactional; retries cannot spend material or award practice again. No general XP or competency changes.
- Basic masonry reveals granite foundation, wall and doorway projector designs (provisional survey costs 6/4/5 granite). Equip the tool and select its held-slot item in inventory, then choose a projection. A translucent local preview follows movement and turn, with wheel or button rotation and an authoritative Check placement survey. The blueprint/slot/pack/research and geometry are checked by the server. No asset download or client-provided research proof. 
- **Not construction settlement:** the existing collision engine supports conservative solid horizontal envelopes only, so floor walking, stacking, traversable doorways, wilderness/territory placement, persistent live construction and multiplayer collision updates are not commissioned. Surveys remain in the existing ±60 m flat candidate extent, compare the outer envelope and cannot consume resources or create structures. The bench has no persistent world mesh and the projector hand model is pending. No migration or story unlock changes.
- Tests: 85 available JavaScript tests passed (including ordered research controls, construction preview dimensions/opening, existing equipment survey and unique icons); client JS syntax passed. Added ExUnit starter craft, research receipt, resource failure, pilot isolation, geometry survey and prerequisite projection assertions. Elixir/Mix unavailable here, so ExUnit, mix precommit, real terrain and live GUI playtest are pending.

## 2026-12-16 — In-game pilot progression

- Added Progression to the game HUD, with Technology and Skills tabs in the existing modal. Technology draws the actual discovered dependency graph (including AND/OR requirements, evidence, facility, competency and site); undiscovered identities are filtered and prerequisite references redacted server-side. Skills display the 15 independent disciplines, persisted competency and verified practice.
- Newly completed basic polymer, basic power pack and basic cutter recipes record one chemistry, energy systems and mechanical engineering practice event respectively; a successful powered deposit cut records one mining event. Practice settles atomically with the existing inventory receipt, not on a retry, failed request or item grant. Existing starter recipes remain accessible without research, no past work is backfilled, no universal XP or automatic competency advancement is introduced.
- Research is read-only until evidence interactions and commissioned research facilities are playable. No new migration, story, manufacturing or travel unlocks.
- Verified locally: 79 available game Node tests passed, including three new progression layout/inspector tests; client JS syntax passed. Added ExUnit projection and transactional practice assertions; Elixir/Mix is unavailable here, so ExUnit, mix precommit and live HUD/playtest verification are pending.

## 2026-12-16 — Per-instance power pack depletion display

- The authenticated personal inventory read model now includes the actual charge and capacity for each Basic Power Pack, including unequipped packs. A persisted zero-charge pack is labelled Depleted Basic Power Pack; nil charge retains the existing full initial state. Other items receive no charge metadata. This is a display name only: the catalog ID, owned instance ID, durability, cutter eligibility, recipes and energy settlement are unchanged.
- Inventory tiles and the equipped power-pack slot display per-instance charge percentages. The existing icon indicates charge level (empty red, low amber, charged green); the inspection panel displays remaining joules separately from condition. A recharge restores the regular name and charge display on the next authenticated inventory refresh. No migration.
- 76 locally available Node tests passed, including distinct empty/full icons, backpack and equipped-slot labels and inspection details. Added an ExUnit persistence/read-model regression for partial, empty, equipped, fresh and recharged packs; Mix/Elixir unavailable here, so server tests and mix precommit remain pending. In-game equip, depletion and recharge presentation require manual verification.

## 2026-12-16 — Recognizable groundside salvage

- Replace generic colored pickup blocks with original deterministic Three.js models: rusted and torn steel plate, angle bracket and hollow pipe; broken non-emissive molded polymer casings with mounting holes, stiffening ribs and scuff marks; bundled copper cable with exposed strands; weathered cylindrical salvaged energy cells with terminal collars, terminals and identification bands.
- Three small tileable shared procedural weathering textures are owned by the loaded surface and disposed on surface clear. Each pickup owns and releases its meshes/materials on collection or removal. Shapes are locally ground-anchored, vary by stable node identity and remain passable hand pickups. No change to positions, quantities, reach, cooldown, inventory, crafting, power, collision or zone archives.
- 74 locally available Node tests passed, including new deterministic geometry, bounded complexity, material lifetime and collection removal regressions. Inspected an offline Blender preview exported from the actual procedural model geometry; native groundside appearance, lighting, performance and gathering still require playtest. No Elixir changes or migration; Mix is unavailable in this environment.

## 2026-12-16 — Bootstrap polymer crafting

- Add a stackable Basic Polymer material (100 g, 80 mL, limit 100) and an ungated personal crafting recipe: one polymer scrap plus one plant fibre produces one Basic Polymer. This is a provisional hand-reworking recipe for reclaimed polymer, not industrial synthesis; it requires no equipment, external facility, charge or research and avoids a first-power-pack dependency loop.
- The Basic Power Pack requires two Basic Polymer, three scrap metal, two copper wire and two salvaged energy cells. Raw polymer scrap cannot substitute. Existing constructed packs, cutter and improvised boots recipes, resource spawns and charge settlement are unchanged.
- Material craft outputs preserve compatible existing stack identities and record the surviving ID in the existing atomic craft receipt. Add a distinct original inventory icon. No schema migration or zone regeneration.
- 71 locally available Node tests passed; added core and persisted craft/replay tests for the complete polymer-to-pack chain. Mix/Elixir is unavailable in this environment, so the ExUnit regressions and mix precommit remain unrun. Native inventory crafting still requires manual verification.

## 2026-12-16 — Groundside item artwork and E interaction

- Add distinct original starter inventory icons, remove floating loose-resource markers, and use E for nearby interaction and targeted gathering. NPCs, doors and gathering use a single dispatch priority; R3 shares the interaction path. Server-owned legacy AI3D doors accept an in-range hold-open request; compiled EQG doors remain static pending dynamic metadata.
- 71 locally available focused Node tests passed, including real Three.js scene regressions, plus client syntax checks. Added a server door range/hold/collision regression; Mix/Elixir unavailable here, so ExUnit and mix precommit are pending. Verify icon presentation, E/R3 target priority and authored entrance animation in native playtest. No migration is required.


## 2026-12-16 — Solid mineral deposits

- Each server-issued, currently available large granite or iron-ore deposit now includes a 0.95 m horizontal collider radius. The client and MapServer use the same swept circle plus 0.30 m pilot body radius; walking and path compression cannot cross a spawned deposit, while clear tangential movement and escape from an overlapping respawn remain possible. Loose granite and other hand pickups remain passable.
- MapServer installs per-session, revision-scoped collider snapshots in the same serialized trusted callback that returns visible nodes, and removes only the matching generation after a successful cut. Snapshot refresh reinstates ready generations; transfer, restore, launch and disconnect clear the old set. This models the currently spawned/issued per-pilot nodes, not static collision for unissued habitat candidates. No per-movement inventory queries, no client-supplied colliders, no persisted collider rows, no change to resources, prices, cutting reach, power or terrain collision. Fixed circular envelopes approximate the irregular visual rock; no climbing or exact mesh collision.
- 59 focused Node tests (including the real Three.js r187 scene tests) and client syntax checks passed. Added ExUnit swept-circle and MapServer per-pilot snapshot/cut lifecycle regressions, with no Mix/Elixir runtime here to execute them or mix precommit. Native playtest and full server suite remain pending. No migration or recompilation of the zone archives.

## 2026-12-16 — Groundside mining visual detail

- Replace faceted placeholder deposits with deterministic irregular, weathered rock geometry, distinct granite and oxidized iron-ore vertex coloration, and shared tiled albedo and bump maps. Buried bases retain the existing authored ground anchors. All textures are original, generated locally, and disposed with the loaded surface; no assets or external network dependency.
- Rebuild the selected Basic Cutter's procedural housing with rounded machined parts, ventilation, fasteners, heat-sink rings, an inset emitter, and a charge display. The beam has a narrow bright core and soft glow. A render-only mesh raycast places sparks, heat and short transient fracture lines on the visible mineral surface. A brief pool-bounded fragment/dust burst starts only on a new successful server-confirmed cut, not a duplicate receipt.
- No changes to resource identities, habitat placement, collision, aim validation, inventory, power costs, extraction duration, or input mappings. Visual effects are local; rock deformation, actual collision fragments, permanent scorch marks and final AI3D models remain separate work.
- 48 focused Node tests passed against the repository's exact Three.js r187 build, including geometry/textures, surface impact, beam, breakup, real gathering-channel callbacks, walking and controller regressions. JS syntax checks passed. Mix/precommit is unavailable here; visual rendering/native playtest was not performed (headless Chromium binary unavailable). Verify visual appearance and performance in the local client. No migration or habitat regeneration.

## 2026-12-16 — Continuous groundside cutter and mouse-look

- Hold either mouse button (or controller RT/RB) with a selected, powered cutter to emit a visible beam even when no mineral is under the reticle. G retains hand gathering and can also activate the cutter. Turning, walking or sweeping the beam onto a deposit remains independent of the trigger; losing the target cancels only extraction progress, not the beam. Server-validated cutting still requires an aimed large deposit, and consumes pack energy only on completed settlement; air shots are visual in this iteration.
- Disable ship pointer navigation while walking, preserve mouse-look during a held click, and allow bounded on-canvas motion while pointer lock is pending/unavailable. Mouse release, focus loss, menus, slot switching and stale controller samples stop the relevant trigger. Ship controls are unchanged.
- 36 Node targeting, pointer navigation, walking and native controller tests passed; client syntax checks passed. Added a Three.js scene-level cutter interaction regression; Three.js and Mix are unavailable in this environment, so run the scene test and existing ExUnit suite locally. Native playtest remains necessary. No schema migration or habitat regeneration.

## 2026-12-16 — Visible cutter and mineral deposit scale

- Distinguish small loose granite (one unit, hand-gathered, 120-second cooldown) from substantial granite and iron ore deposits (two units, cutter required). A deterministic quarter of remaining rocky-cell candidates become loose granite; new loose-stone IDs do not rewrite historical deposit receipts. Positions and existing archive/sidecar remain unchanged. Larger boulders are local provisional render meshes, not new solid world collision.
- Present an original metre-scale procedural cutter in the pilot's right-hand view while its slot is selected, with a charge indicator, centre reticle, progress arc and beam from its nozzle. Pitch and yaw must intersect the inner volume of a large deposit; server checks live ground, a 0.5–4 m horizontal range, an aim tolerance for pose latency, and existing swept terrain clearance. No hand-gather bypass for deposits and no cutting loose stones. Existing powered settlement, equipment slots and generation receipts remain authoritative.
- Three pure Node targeting tests and client JS syntax checks passed. ExUnit tests added for loose-versus-large resources and vertical aim; Mix and Three.js runtime dependencies unavailable here. Native visual verification, actual boulder terrain placement, SBS and headset control remain pending. No migration or habitat regeneration.

## 2026-12-16 — Primary and Secondary held equipment

- Add two persistent held-equipment slots under Character Equipment, separate from wearable Hands and the backpack. Select the Basic Cutter and equip it explicitly to Primary or Secondary; move only into a vacant compatible slot, or unequip. The surface uses keys 1 and 2 to select the active slot (session-local, defaults to Primary). Only a functional cutter in the selected slot and an equipped compatible pack can mine; changing slot or cutter instance resets extraction progress. Existing item identities and pack charge are preserved with no schema migration. No weapon or combat changes.
- Six Node inventory panel tests plus updated client syntax checks passed. Added/updated ExUnit coverage for incompatible/occupied slots, persisted moves, backpack rejection and cutter switching; Mix unavailable here. In-game layout and held-slot switching require manual verification.

## 2026-12-16 — Powered surface cutter playtest

- Craft the existing Basic Cutter and equip the Basic Power Pack. Face granite or iron ore within 4 m and hold G for a server-timed three-second cut; release or loss of target cancels progress. Hand gathering stays on G. Mineral grants and 6,000 J expenditure settle atomically with renewable receipts; packs start at 60,000 J and persist charge separately from condition. Press R inside the developed settlement core to recharge for free (provisional service, not a modeled charger).
- The existing verified habitat map is unchanged on disk. A deterministic subset of existing rock candidates within 72 m of a branch/tree habitat becomes iron ore, retaining positions without overlapping minerals. Retired granite receipts are retained. No ore refining, new campaign objective, combat weapon, remote beam replication, or AI3D held model is introduced.
- Added power, habitat, mining settlement and client aiming regressions. Executed two pure Node cutter tests and JS syntax checks successfully; existing Three.js-dependent test could not run here (dependency missing), and Elixir/Mix is unavailable. Apply the pack-charge migration, then run the focused ExUnit and Node tests and verify actual terrain/beam/recharge in the local client before considering this commissioned.

## 2026-12-15 — Local hand gathering playtest

- Add seven provisional material definitions, collision-filtered Earth resource nodes, temporary client meshes and G interaction. Authenticated serialized surface callback validates proximity and clear path; inventory grant receipts make each node once-only per pilot. No schema change, shared depletion, regeneration, AI3D asset distribution, crafting or story advancement. Only enabled by explicit loopback development playtest flags. Tests added for capacity, invalid requests, pilot isolation and client selection; actual EQG/native verification and Mix/Node execution pending. See [Groundside first craft](docs/GROUNDSIDE_FIRST_CRAFT.md).

## 2026-12-15 — Energy systems from personal pack to spacecraft core

- Adopt the Basic Power Pack as Groundside's first wearable power source and a foundation for research into advanced packs, industrial modules, vehicle systems and spacecraft cores. Update starter recipes and tutorial acceptance, define distinct energy capacity/output/charge, replay-safe energy settlement, accessible recharge, and a future compatible installed core requirement for flight. Preserve existing functional ships, campaign progress and the separation of ownership/use from research/manufacturing. See [Energy systems](docs/ENERGY_SYSTEMS.md) and [Groundside first craft](docs/GROUNDSIDE_FIRST_CRAFT.md). Recipes, technology dependencies, charge balance, charging and ship-core fitting rules are proposed; no runtime, migration, assets or deployment changed. Documentation only; tests not run.

## 2026-12-15 — Groundside starts from nothing (direction accepted)

- Adopt tutorial-led hand gathering and self-crafted starter tools and wearables. Supersede the public locker handout. [First gathering and crafting slice](docs/GROUNDSIDE_FIRST_CRAFT.md) records provisional resources/recipe, server authority, recovery and acceptance checks. Prioritize this vertical slice before advanced production or ship recovery. Update public game-direction copy and mark older drafts superseded where inconsistent. Existing pilot state, First Run IDs, progress and receipts remain unchanged. Exact balance, final chapter steps, land and death rules remain open. Documentation/public copy only; no gameplay changes, deployment or tests run.

## 2026-12-15 — Character equipment and backpack

- Add a Dune-inspired SpaceNova paper-doll panel alongside the personal backpack, with head, body/suit, hands, legs, feet, back, shield and power pack presentation slots. Unknown occupied server slots remain visible. Worn entries are shown only in equipment slots and remain part of authoritative personal storage; selectable details expose wearability and condition. Original schematic silhouette, not an actual player model. Slot labels are provisional UI design, not new game rules. No equipping, unequipping, stat effects, multi-slot suits, gear grants or character-model changes. Regression test added; native visual verification pending.

## 2026-12-15 — MMO inventory presentation

- Personal inventory defaults to a six-column visual stack grid, expanding beyond 30 cells without introducing a slot capacity rule. Separate tabs for ship cargo, loose ship gear and installed loadouts. Select a stack for authoritative condition, quantity, category and available mass/volume; preserve the surface placement preview action. Category glyphs are placeholders until item icons are authored. No drag-and-drop, transfer, equip, destroy or settlement mutation introduced. Client and server regression execution pending.

## 2026-12-15 — Earth-surface registration checkpoint

- Atomically provision new pilots at Earth Arrival Site, using the existing server-validated passenger/berth checkpoint; reconnect preserves location and docked join closes the Atlas. Old isolated Sector 1-1 tests retain legacy entry. Explicit development-only helper relocates a logged-out pilot on the initial Earth voyage. This does not yet implement the stranded physical ship, disabled drive, survey/mining/research/fabrication tutorial, or launch progression lock; the orbital berth remains a transitional internal representation. Existing established accounts are not migrated. Added regression test; execution pending. Remove unused content manifest binding.

## 2026-12-15 — Native content patcher v1

- Replace waiting placeholder/debug-only readiness with a real selected-server manifest and native downloader. Explicit operator content root, immutable digest URLs, bounded manifest, SHA-256 and size verification, atomic installation, cached revisions, byte progress. Local staging fixture supplies current Earth and terminal; no public content publication or VPS deployment. v1 supports one EQG plus equipment GLBs; only official HTTPS and loopback servers, no redirects, no custom SOCKS integration, no resume/delta compression or signed independent catalog. Native/Elixir regression tests and end-to-end download remain unverified.

## 2026-12-15 — Explicit local equipment playtest

- Add a debug-only native readiness attestation limited to the exact HTTP loopback development origin and explicit environment flag, with both known candidate digests verified. Public published-content readiness remains unchanged. Add an isolated Linux development client staging script and manual IEx-only local pilot fixture grant. Placeholder fixture mass/volume are not gameplay balance. No VPS deployment, public grant, live placement confirmation, territorial claim or publication. Requires local dev server, compiled Earth and a local pilot; new tests and native run unverified.

## 2026-12-15 — Restored equipment client synchronization

- Owner reported all four settlement/restoration tests passed. Replicate the revision-scoped restored instance snapshot through the authenticated surface channel. Native renderer loads digest-addressed GLBs once per unique model, instantiates durable transforms and applies the same radius-expanded equipment collision before enabling surface movement. Missing/invalid models pause movement; no server-side per-step database reads. Provisional 128 MiB compressed unique-model budget. No owner inventory details in the public snapshot. Entry/reconnect synchronization only; live confirmation and update broadcasts remain disabled. New JS and DB tests not run here.

## 2026-12-15 — Persistent equipment collision restoration

- Owner reported native ghost unit tests passed. Restore placed equipment's durable collision snapshot from PostgreSQL after Repo starts and before the compiled world supervisor starts. Compiled surface movement and pose validation use conservative radius-expanded equipment AABBs alongside static collision. Fail closed on invalid/mismatched revisions; no owner session required. Provisional 512-object ceiling and reserved arrival-to-return rectangle; apply both to survey and settlement. New Core and DB restoration regression tests not executed here. No live placement confirmation, client collision replication/rendering, publication or territory policy change.

## 2026-12-15 — Native inventory placement ghost

- Owner verified both equipment settlement tests. Add authenticated owned-asset descriptor, native read-only content-addressed equipment GLB reader, personal inventory preview selection and translucent surface ghost with rotate, cancel and explicit server survey. Confirmation remains disabled; local candidate install is a development input only and does not satisfy published-content readiness. No default grants, land permissions, persistent collision restoration or production deployment. New client/Rust tests and manual in-game verification pending.

## 2026-12-15 — Authenticated personal inventory and equipment survey

- Owner verified local textured equipment preview. Expose personal industrial holdings in the authenticated inventory panel. Add read-only placement survey using MapServer's real avatar pose and pinned model/manifest digests. Add settlement regression tests for consumption, replay, overlap and denial. No default item grant, public placement confirmation, native placement controls or launcher change. Dynamic collision restoration, protected-area policy and native asset readiness remain prerequisites. Tests not executed here.

## 2026-12-15 — Local equipment placement preview

- Owner reported Core placement tests passed. Add an explicit loopback browser preview of the verified local EQG and equipment GLB using Three.js and existing EQG collision index. Temporary instances, rotation, collision envelope and interaction marker; provisional local reach/ground/overlap checks. The preview stages files in a temporary directory and does not modify assets or package them in normal builds. No inventory, server placement, claim rights, live collision or launcher change. JS regression tests added; browser and new tests not executed locally. See [local equipment preview](assets/README.md#local-equipment-placement-preview).

## 2026-12-15 — Player-placeable equipment foundation

- First actual equipment export validated locally by the owner. Add conservative compiled-surface placement survey, durable placed equipment records and internal atomic inventory settlement with server-approved asset binding and replay protection. No default commission or live gameplay route, renderer, ownership claim or distribution change. Provisional geometry constraints and missing integration/tests documented in [Groundside infrastructure](docs/GROUNDSIDE_INFRASTRUCTURE.md). Pure geometry tests added, not executed; database migration and transaction verification pending.

## 2026-12-15 — Standalone equipment candidate loader

- Add `SpaceNova.World.EquipmentAsset.load/3` and a read-only `mix run --no-start scripts/check-equipment.exs` diagnostic for manually copied equipment exports. Game asset key and exported identity remain separate. Validate candidate metadata, size/hash, GLB structure and embedded resource references; report base-colour texture metadata. Local GLB/JSON files are ignored. See [asset layout](assets/README.md#local-equipment-candidates). No renderer hookup, publication, deployment, claim ownership or launcher change. Regression tests added; Elixir/Mix unavailable in authoring environment, tests and actual local export verification pending.

## 2026-12-14 — Groundside: the new first SOL chapter, drafted for review

- Author [Groundside](docs/story/01-sol/00-groundside.md) (`sol.groundside`), the chapter played before First Run, following the MISSION_DESIGN section 11 template: three separately accepted assignments, nine objectives persisted as seven story steps, complete dialogue, evidence provenance, server-confirmed triggers with their owning components, durable effects and reward IDs, per-mission failure and recovery, compatibility rules, test cases and open decisions. **Draft for owner review; nothing implemented and no code written.**
- **Corrects a real error in the previous proposal.** The prologue revision had proposed prepending the ground steps into First Run. MISSION_DESIGN section 2 records chapter identifier `prologue`, step range 1–10 and reward `prologue:first_run` as compatibility anchors that may not be renamed, and section 5 records that `story_progress_step_range` requires step 1–10 for every row. Prepending seven steps would have produced a seventeen-step chapter, broken that constraint and renumbered every step existing progress points at. Groundside is therefore its own chapter with seven steps that fit the existing constraint unchanged, and First Run is not touched at all — only its eligibility moves.
- Splits the rewards so nothing is double-granted: Groundside issues `sol.groundside:airworthy` and `sol.groundside:first_fabrication`, and deliberately does **not** grant the Helios courier licence, credits or Helios standing, which remain First Run's existing settlement under `prologue:first_run`. Narratively the split is also the better one — Groundside gets you a ship, First Run earns you your wings.
- Specifies that existing pilots never play it: any pilot with a `prologue` row at any state reads Groundside as satisfied, receives none of its rewards, and is never sent to Earth's surface to repeat content they have already passed in the fiction, per section 32's prohibition on resetting players or invalidating progress. Lists the early, middle, paused, failed and completed prologue states that must be verified before deployment, and the rollback behaviour.
- Names every implementation dependency rather than assuming an event exists, per section 6: chapter selection in `SpaceNova.Story`, which is hardcoded to Prologue; a pure Groundside transition module; personal inventory and equipment slots; item definitions with slots, blocked by `Core.Equipment.Catalog.inventory_bucket/1` raising on any category beyond laser, generator and shield; evidence recording from a world object; deposits with validated footprints; active extraction; production jobs; the research lifecycle; recipes and manufacturing attribution; and surface facility placement, which is currently nil. The skill catalog, technology graph, visibility rules and capability model it builds on are implemented and tested.
- Records the risk plainly: Groundside is the only route to orbit for every new account, so if collision, ground support or the return route fail at the 45° N, 110° W anchor, every new pilot soft-locks and the game is unplayable for new accounts. Terrain verification is a precondition of implementation rather than a later pass, and the two surface-travel objectives must not be enabled before it passes.
- Seven decisions left open, including approval itself, surface death handling during the chapter, the single proposed new NPC, and the starter ship's name.

## 2026-12-14 — Passage clearance as a research gate (proposal)

- Record the owner's direction that SOL is the first phase, begins on Earth, ranges across other SOL bodies, and ends with pilots researching wormhole travel to cross to another system, with tougher enemies beyond SOL as a softer deterrent. See [passage clearance](docs/story/PASSAGE_CLEARANCE.md).
- Most of this is the existing structure and nothing is renumbered: `01-sol/README.md` already runs chapters 00 First Run to 05 The Gateway with chapter 05 titled "Earn passage clearance"; `interstellar-navigation.md` already locks wormhole discovery and transit behind a server-owned completion event that First Run alone does not grant; and `CAMPAIGN.md` already gives SOL's objective as recovering an authenticated passage calibration record and earning clearance for the first crossing. The one real change is what kind of gate chapter 05 is — a campaign completion event today, a research requirement as proposed.
- The established lore already makes it a knowledge gate, which is what makes the change cheap. The passages predate human expansion: surveyors charted them and engineers developed beacon technology to stabilize approach and exit, and the Resonance Array works only with calibration data. So what a pilot researches is how to cross a passage and survive, not how to build one, and SOL's existing calibration record is already discovery evidence in the sense the research system uses. No new mechanism is required.
- Proposes `passage_transit` as a convergence node drawing prerequisites from precision electronics, energy systems and navigation rather than sitting at the end of one ladder, hidden until the pilot holds the calibration record. This makes chapters 01 to 04 feed the gate rather than merely precede it, and is the clearest use of the cross-disciplinary and cross-system dependencies sections 19 and 21 call for.
- Surfaces the decision this forces, which sections 27 and 37 leave open: section 27 says the campaign must not be the only meaningful path, while `interstellar-navigation.md` requires a campaign completion event. Proposed resolution is to gate on the evidence rather than on the quests — the calibration record exists only at places out in SOL, so a pilot who accepts no missions can still get there, but nobody reaches the crossing from a workbench on Earth. A consequence worth having: if records are tradeable, the first crossing becomes something a player can sell, which suits a campaign about who controls who can leave, and section 25 already constrains it correctly since purchase conveys the discovery and never the research.
- Confirms that tougher enemies beyond SOL are permitted as stated: section 4 forbids enemy scaling based exclusively on character level, and difficulty attached to place is a different thing. Recommends keeping it a deterrent rather than a second hard gate.
- Design documentation only. No code, chapter identifier, schema or runtime behaviour changed. Five decisions left open, one carrying a stated proposal.

## 2026-12-14 — Record what transfers from the Dune: Awakening reference

- The owner cites Dune: Awakening as the source of the research-your-way-to-space idea. Section 1 already frames it as a gameplay reference rather than a specification to copy; the [prologue revision](docs/story/PROLOGUE_EARTH_START.md) now records what was actually checked so a later reader does not re-derive it.
- The structural finding that matters: in Dune: Awakening flight is **not** the tutorial payoff. The ornithopter is a mid-progression milestone costing 300 Intel to unlock the research branch plus 30 for the vehicle, which community guides put at roughly 25 hours in for an efficient player, and the early game hands out a ground vehicle instead while deliberately gating the research system itself. Dune can afford that ramp because Arrakis is the content; SpaceNova's content is twenty-nine solar systems and the ground is the on-ramp, so the same gate in the same place would bury the campaign that `CAMPAIGN.md` places in space from chapter 1.
- Records the two honest readings — faithful to Dune's structure, meaning a long grounded early game with the campaign behind it, or faithful to Dune's mechanic compressed into a prologue-length arc — and marks the compression this document proposes as a deliberate choice rather than an accident of borrowing.
- Worth taking: the discovery-to-schematic-to-fabrication loop the proposed steps already encode, and Dune's character-creation choice between a locked and unlocked research menu, which is a tested answer to the existing skippable-for-veterans principle. Worth reconsidering: the proposal excludes ground vehicles on the grounds that feeling the carry limit makes a rover meaningful, while Dune gives the ground vehicle early, so the rover may belong at the end of the prologue or in chapter 1. Not to take: base decay and offline destruction, which section 13 forbids without explicit approval, PvP zoning, which is open in section 37, and the used-part damage economics, which cut against the established repair model.
- Design documentation only. No code, identifier, schema or runtime behaviour changed.

## 2026-12-14 — Prologue revision proposal: researching your way off Earth

- Record the owner's decision that SpaceNova opens on Earth's surface and the prologue is rewritten to accommodate it, with the ground sequence built around researching the starter ship back into service before reaching orbit. The stated reason is the technology tree: skill- and technology-driven advancement has nowhere to be taught in an orbital opening that begins with a licensed pilot in a leased ship. See [prologue revision](docs/story/PROLOGUE_EARTH_START.md).
- Proposes seven server-verified ground steps at the existing Continental Gateway arrival anchor — personal inventory, equipment slots, surveying the dead drive for discovery evidence, active extraction on the authorized taxi route, public refining, researching the drive component, then fabricating and fitting it and lifting off. The step that teaches how a research opportunity comes to exist at all is flagged as the one to protect in review, since the evidence model, hidden-branch visibility and research lifecycle all hang off it.
- Proposes the airframe be given and its airworthiness earned, rather than a spacecraft built from ore. The direction's own illustrative chain runs ore through refining, alloy processing, precision fabrication and aerospace assembly; that is a mid-game arc and an impossible first hour. A grounded hull keeps the technology tree as the literal gate to space, bounds the first task to one component, preserves "complimentary" in a defensible form, fits the working-class register, and means a broken production step leaves a pilot stalled rather than stranded.
- Presented as a rewrite, implemented as new steps prepended to unchanged ones. Steps 2 to 9 are untouched including the `data_chip` flag and the Chapter 1 hook, and step 1 keeps its trigger exactly with only its prose changing from undocking to lift-off. That satisfies section 23's preservation of step and objective identities, progress, evidence and receipts, and section 32's rule that an onboarding change must not reset existing players, remove earned ships or invalidate campaign progress.
- Records what the proposal deliberately excludes and why: base construction, because land-claim limits, shared ownership, offline vulnerability and decay are all open in section 37 and a tutorial must not require a choice the design has not made; ground vehicles, because feeling the carry limit is what makes a rover meaningful later; and surface death handling, which needs its own answer. Names the consequences to weigh, chief among them that routing the only path to space through a production chain makes soft-lock existential — terrain, collision and return-route verification at the arrival anchor become hard preconditions, and a stated recovery path for lost prologue materials is required.
- **Design proposal only.** No code, identifier, schema, runtime behaviour or implemented step changed; a pointer was added to `docs/story-first-run.md`, whose design remains current. Eight decisions are left open for owner review, three of them carrying a stated assumption. None of steps G2 to G7 can be implemented today: they depend on milestones 2, 3, 6 and 8, and `Core.Equipment.Catalog.inventory_bucket/1` still raises on any category beyond laser, generator and shield, which blocks adding an environmental suit at all.

## 2026-12-14 — Capability model: ownership, use, repair and manufacture separated (section 5)

- Implement section 5's fundamental rule as pure `Core` logic. Seven capabilities resolved independently — own, equip, operate, benefit, repair, manufacture, trade — so that receiving a thing confers its protection and use without conferring the knowledge to mend or build it. `assess_all/3` returns the whole table for one thing and one pilot, and every refusal names the specific missing technology, competency, facility, tool or material rather than being merely final. See [capability model](docs/CAPABILITY_MODEL.md).
- The worked example is the first test and passes end to end: a maker researches, trains, builds a laboratory and manufactures an environmental suit; the recipient owns, wears, operates, is protected by and may trade the same suit while being refused repair and manufacture with reasons; and once the recipient researches the technology and trains environmental science to 2, repair begins working while manufacture still does not, because repair competency is not manufacturing competency.
- Two guarantees are structural rather than conventional. `Requirements` has no field capable of gating ownership or benefit on research, which is what section 5 forbids, and a test asserts the absence of `required_technologies`, `owning_technologies` and `required_level`; a future design wanting that behaviour must change the data model deliberately. Manufacturing deliberately does not require owning an example, since requiring one would make the first of anything impossible.
- `manufacture: nil` and `repair: nil` are meaningful rather than missing: a derelict's reactor may be ownable and repairable without anyone knowing how to build one, and is refused as not manufacturable instead of as a list of absent prerequisites. `operating_skills` is empty by default and carries `operating_note`, so the justification section 5 requires for operation-specific training is recorded beside the requirement and a reviewer can see whether one was offered.
- Failing closed throughout: an unrecognized discipline in a recipe is never satisfied however high the pilot's level in it, so a typo blocks the action instead of quietly removing the requirement; an unknown capability is refused rather than permitted; and a holder built from nothing can do nothing. Repair additionally requires an owned instance that is actually damaged, so repairs cannot be ground on intact equipment, and `:benefit` requires an equipped instance above a serviceability threshold that is the caller's option rather than a constant.
- Executed: 93 ExUnit tests, 0 failures, across all four Core suites run together under Elixir 1.14 — 29 of them new for the capability model. The project targets Elixir 1.18 and hex.pm is unreachable from this environment, so `mix test`, `mix format --check-formatted` and `mix precommit` were not run. **Nothing calls this model.** No inventory, loadout, repair or manufacturing path consumes it and no player action is decided by it; it is inert until item definitions carry these requirements. `Core.Equipment.Catalog.inventory_bucket/1` still raises on any category beyond laser, generator and shield, which blocks adding an environmental suit to the item catalog at all and is the next thing to fix.

## 2026-12-14 — Skill and technology persistence tests, and a probe-resistance fix

- Add 39 database-backed tests for `SpaceNova.Skills` and `SpaceNova.Research`, covering idempotent grants, prerequisite and competency gating, cross-pilot isolation, level clamping at both ends, practice never conferring a level, a stored discipline the catalog no longer knows being ignored rather than revived, a stray completion event not awarding research to the wrong pilot, and the absence of any revocation path. Also asserts that acquiring equipment confers no research, which is section 5's rule.
- Fix a real leak found while writing those tests. `begin_research/3` checked discovery and eligibility separately, so a retired technology reported as ineligible while the graph reported it as undiscovered. That difference is what a probe reads to learn an identity exists. It now decides from `Visibility.state/3`, so the context and the interface agree by construction, and an undiscovered or retired technology is refused as unknown. A technology already in progress is also now recognized without attempting an insert.
- Record an open decision the fix surfaced: research already in progress when its technology is retired currently reads as undiscovered, so it disappears and leaves a row nothing will complete. In-progress research is not acquired knowledge, so section 19 does not settle it; surfacing it as abandoned, completing it as a courtesy and cancelling it explicitly are all open, and no code depends on the current behaviour.
- **The new tests have never been executed.** hex.pm is unreachable from this environment, so the umbrella's dependencies could not be fetched and no test requiring Ecto or a database can run here. They will run for the first time on a machine that has the dependencies and a database, and may need correction when they do. CI compiles `lib/` with warnings as errors but does not compile or run `test/`. `mix test`, `mix format --check-formatted` and `mix precommit` were not run. Nothing is wired to gameplay and no pilot can gain competency or research anything.

## 2026-12-14 — Skill and technology persistence

- Add `player_skills`, `player_technologies` and `player_discoveries` with the `SpaceNova.Skills` and `SpaceNova.Research` contexts. Three tables rather than columns on `player_equipment`: competency and knowledge are not items, and that row is the single JSON document the ARCH-001 audit records as needing replacement rather than extension.
- Every grant is idempotent by unique index, so a duplicate event, a reconnect or a repeated dialogue makes the second attempt a no-op instead of a second row. `player_technologies` admits only two states by check constraint: in progress with no completion time, or researched with one that cannot precede the start. `complete_research/2` only advances a row already in progress, so a stray completion event cannot award a technology the pilot never began.
- `SpaceNova.Research` deliberately exposes no function that deletes acquired knowledge; that is how section 19's rule against silent revocation is kept rather than merely stated. Stored discipline names resolve against the catalog instead of through `String.to_atom`, so database content cannot create atoms and a discipline dropped from the catalog cannot be revived by reading an old row.
- Levels are clamped by the catalog before being written and an unrecognized discipline is refused rather than silently created. `record_practice/3` counts that a pilot did a discipline's work and deliberately does not change their level; the advancement curve remains open (section 37). The counter is per discipline, never pooled, never spent and never transferable, which is what distinguishes it from the general experience section 4 forbids. `knowledge/1` returns facilities and manufacturing empty, so a technology requiring a laboratory correctly reports as not eligible rather than skipping the requirement.
- **Not verified beyond compilation.** hex.pm is unreachable from this environment, so the umbrella's dependencies could not be fetched: this layer was never compiled against Ecto locally, its migration has never been run, and it has no tests. CI on commit `c47ea63` did compile it with `mix compile --warnings-as-errors` against the project's Elixir and Ecto, which confirms the schemas, queries and contexts are valid and warning-free, but compiling is not working. Running the migration and exercising these functions against a real database is required before anything calls them. `mix test`, `mix format --check-formatted` and `mix precommit` were not run. Nothing is wired to gameplay, no channel or interface exposes any of it, and no pilot can gain competency or research anything. The migration was hand-written with a checked timestamp because `mix ecto.gen.migration` could not run without dependencies.

## 2026-12-14 — Skill and technology foundations (SKILL-001, TECH-001, TECH-002)

- Add the discipline catalog and the technology dependency graph as pure `Core` modules, with no persistence, no content and no advancement. Fifteen disciplines, each with a structural ceiling so every derived benefit is bounded; `energy_systems` and `xenoscience` are added to section 18's thirteen because section 21 names both as foundational research disciplines and a technology cannot belong to a discipline the skill catalog lacks. See [skill progression](docs/SKILL_PROGRESSION.md) and [research system](docs/RESEARCH_SYSTEM.md).
- Prerequisites are an expression rather than a flat list, supporting nested all-of and any-of so genuinely different routes to the same knowledge can be described. `{:all_of, []}` is a root; `{:any_of, []}` can never be satisfied and is rejected rather than shipped. Nothing records a tier or rank: depth is a consequence of prerequisites, not a number anyone assigns.
- Catalog validation refuses to load duplicate identifiers, prerequisites naming technologies that do not exist, a technology listed twice in one group, self-dependencies, dependency cycles, unknown facilities, unknown disciplines, skill requirements outside a discipline's range, unsatisfiable groups, malformed expressions, blank identifiers, malformed or repeated unlocks, malformed evidence, and nodes no sequence of research could reach. Cycles normalize to start at their smallest identifier so the same content error reports identically whatever order the catalog was written in, and reachability is computed only once references are sound so a cycle does not bury its own cause under its consequences. Unlock identifiers are checked against real recipes only when a caller supplies the known set, which recipes do not yet have; no change to the module is needed when they do.
- Separate the six knowledge states of section 20 and filter them server-side. `Visibility.visible/3` drops every undiscovered node before anything reaches a client, so an unexplored system's research branches and the campaign content gated behind them cannot be read off a payload. A hidden technology is revealed by any one piece of its evidence while still requiring all of it to become eligible. Researching never implies the ability to build: `:manufacturable` depends on a production system that does not exist, so it is currently unreachable by design. `blockers/3` reports which prerequisite, evidence, facility or skill is missing and the level actually held, so a locked node can be explained rather than merely shown.
- Honour section 19's rule against silently revoking knowledge: a technology removed from the design is marked retired rather than deleted, so stored knowledge always resolves. A retired technology a pilot researched still reads as researched; one they never researched is undiscovered and cannot be worked toward.
- The shipped technology catalog is deliberately **empty**. No identity, discipline assignment or prerequisite chain is approved, and the illustrative graph from the design documents lives in the tests instead, where it exercises cross-system convergence without becoming content. A test asserts that no overall competency figure is exported, so adding a character level later breaks a test rather than passing as a convenience.
- Executed: 64 ExUnit tests across the three new suites, 0 failures, run locally against the pure Core modules under Elixir 1.14 — 13 for the discipline catalog, 31 for graph validation, 20 for visibility. The project targets Elixir 1.18 and hex.pm is unreachable from this environment, so the umbrella's dependencies could not be fetched: `mix test`, `mix format --check-formatted` and therefore `mix precommit` were not run, and no Elixir version-specific behaviour was checked. No schema, migration, runtime wiring, interface or deployment change; nothing is reachable from gameplay yet, and no pilot can gain competency or research anything.

## 2026-12-14 — Verified spacecraft asset integration (OPT-006C consuming side)

- Close the last gap in the validated-asset chain: the game now reads the `.ai3d-install.json` receipt that `ai3d install-ship` writes beside an installed GLB and verifies the bytes it holds before parsing them. An asset is displayed only when the receipt parses under schema `ai3d.install_receipt.v1`, carries an own entry for that filename whose `runtime_id` matches the model being installed, and whose recorded byte length and SHA-256 both match the fetched bytes. Every refusal keeps the procedural hull, reports why on the console and parses nothing.
- Fetch the asset as bytes and parse through the existing `parseGltf(bytes, "")` seam rather than handing a URL to the loader, because a URL carries nothing to verify. The empty base path is part of the contract: a GLB parsed with a resolvable base path could fetch external `.bin` or texture files after the check, leaving the hole open in a narrower form. An installed spacecraft asset is a single self-contained file, which is what install-ship copies and records one digest for.
- Report rather than enforce the manifest-backed `validated` flag, matching install-ship's deliberate decision to warn while Studio does not yet write the runtime manifest; an unvalidated install renders and logs that its validation and staleness were not confirmed. Memoize the parsed receipt per directory for the session, rejected fetches included, so a spawned NPC fleet cannot turn a missing asset into a request storm; both fetches use `cache: "no-store"`.
- Added `ship_asset_receipt.mjs` with `ship_asset_receipt_test.mjs` (7 tests, 15 distinct identity failures) and extended `ship_model_assets_test.mjs` to 8 tests covering nine refusal paths that must never reach the parser, an unvalidated install, one receipt read across four spawned ships, and an entity that disappears mid-verification. `node --test js/game/*_test.mjs` executed: 820 passing, 0 failing, against an 810-passing baseline on the unmodified checkout.
- No asset is registered in `SHIP_MODEL_ASSETS`, so no visual is enabled and the procedural hull remains what every pilot sees. Elixir is unavailable in this environment, but CI on this commit passed all three triggered workflows: the Linux server package build ran `mix compile --warnings-as-errors`, `mix assets.deploy` and `mix release space_mmo`, which confirms the new ESM import resolves and bundles under esbuild rather than only under `node --test`; SOL free-flight ran `node --check` on the edited `stereo_view.js` plus its targeted Elixir and Node suites; the Windows installer built. No Elixir source changed in this commit. Still not run: the full `mix test` suite, `mix format --check-formatted`, and therefore `mix precommit` as a whole, and any GUI, multiplayer or SBS verification. This path has not run against a real GLB in a browser. Studio-side manifest persistence remains outstanding in AI3D. See [spacecraft asset verification](docs/SPACECRAFT_ASSET_VERIFICATION.md).

## 2026-12-14 — ARCH-001 existing gameplay system audit

- Record the [system audit and compatibility matrix](docs/ARCH_001_SYSTEM_AUDIT.md) read from source at `e8be3b2`: what each gameplay system implements today, what the game direction requires of it, what is reusable, and what needs migration. Establishes that the spacecraft milestone was not complete and that the verified-asset gap above was the smallest unblocked milestone available.
- Findings that change sequencing: inventory is one JSONB column per player rather than a container system, so INV-001 is a structural migration and only its locking and server-owned-capacity discipline carries forward; cargo tonnage is charged against whichever hull `account.ship_id` names, so per-vehicle holds are a behavioural change needing an explicit migration decision; `player_equipment.skill_points` and `items.skill_tree` encode exactly the general-progression model section 4 forbids, including a reset counter, and need an owner-approved retirement path rather than a silent overwrite; `unique_index(:quest_instances, [:user_id, :mission_id])` forbids the independent accepted instances repeatable contracts require. `Core.World.SurfaceFootprint` already validates grade, relief and coverage for grid-aligned footprints, so base construction extends a tested primitive instead of introducing a competing world representation.
- Audit only. No schema, runtime, gameplay or deployment change, and no design approved. Four new open decisions are raised for owner review and no default was chosen for any of them. Read from source rather than executed: no `mix` compilation, test or migration was run.

## 2026-12-14 — Quest and achievement dependency graph (design)

- Document the [quest and achievement graph](docs/QUEST_AND_ACHIEVEMENT_GRAPH.md): campaign continuity, optional side quests, research expeditions, contracts, dynamic encounters, tangible rewards and verified accomplishments without general XP. Add a spoiler-free public graph and example alternative solutions.
- Preserve First Run, the five-act campaign and SOL chapter approval/verification gates, permanent NPCs, progress, evidence and receipts. Optional campaign participation does not currently bypass passage clearance. Starting location and alternative clearance remain open. No gameplay, schema or deployment changes; spacecraft construction remains the current priority.

## 2026-12-14 — Interstellar technology dependency graph (design)

- Record the [technology graph](docs/TECHNOLOGY_GRAPH.md), discovery lifecycle, cross-system prerequisite convergence and future catalog validation requirements. Add an illustrative graph and research lifecycle to the public game-direction page, with explicit placeholder content.
- No global levels, no offline mining, no research granted by item ownership. Personal skills, technology knowledge and industrial facilities remain independent. Spacecraft construction remains the immediate implementation priority; research runtime, schema, content catalog and live deployment are deferred.

## 2026-12-14 — Game direction: skills, technology and planetary industry

- Establish the [game design direction](docs/GAME_DIRECTION.md) and a public `/game-direction` page. No universal character levels or general XP progression; distinct skills and research dependencies; equipment benefits available to recipients without transferring repair or manufacturing knowledge. Active mining only, with player-built surface bases, refining and fabrication planned.
- Retain the complimentary SunRacer concept; initial spawn and ship introduction remain undecided. Finish spacecraft construction first. Keep generative NPC creation and plan modular character assembly as an alternative. No gameplay mechanics or production deployment changed by this documentation and website update.

## 2026-12-13 — SpaceNova identity audit

- Removed the one-time rename utility from the active branch and updated migration notes. Retained existing browser session and remember-cookie names, old public-origin migration and old environment-variable fallbacks for compatibility; all new project names use SpaceNova.
- The generated vegetation attribution was updated with unchanged encoded payload and SHA-256. Owner reported 1,751 passing tests before the launcher readiness change and confirmed its 0% waiting state by screenshot. Final regression run, repository rename and production upgrade checks remain pending. No publishing or deployment performed.

## 2026-12-13 — Pre-publication launcher readiness (rename branch)

- Replace Play with a zero-percent game-content progress bar while no publishing source is configured. A previously imported archive is not evidence of a published catalog.
- Remove manual EQG picker and its native IPC permission/command. Retain exact-digest local read/check commands and the verified installation primitive under test.
- Both launcher navigation and direct native game activation require the shared published-content gate. During this milestone it always reports waiting; no catalog fetch, simulated transfer, automatic retry or upload is performed.
- Add regression checks for the fail-closed gate and launcher markup. Changed tests and runtime verification pending. Actual AI3D publishing, catalog resolution and download progress are deferred until the identity migration is complete.

## 2026-12-07 — SpaceNova public domain migration

## 2026-12-07 — Smooth automatic door animation

- Interpolate replicated door samples every rendered surface frame, capped at 120 ms of visual lag. No client prediction or changes to authoritative door gates, walking speed or camera collision. Door reversals interpolate from the current displayed position.
- Added pure Node regression coverage; local runtime verification and mix precommit pending. Visual doors may briefly lag the authoritative gate by one interpolation interval.

## 2026-12-07 — Automatic AI3D entrance groups

- Opt-in v3 layout derives swept door envelopes and durations from existing interaction metadata. MapServer owns each group's fraction and holds it open for nearby pilots; conservative gate blocks until fully open. Native renderer samples existing door clips from replicated fraction, camera uses matching baked walls and active gates. Walking speed remains 3.6 m/s; legacy layouts unchanged.
- Added pure door lifecycle and client animation tests. Actual bake, Elixir/JS tests, mix precommit and multiplayer/SBS manual verification pending. No per-leaf moving collision; one group per building and open-pose wall bake retained.

## 2026-12-07 — Smooth AI3D interior movement

- Replaced the native camera's full-footprint snap guard with the matching locally baked v2 collision rectangles and 0.30 m clearance. Server movement, 3.6 m/s speed and door state are unchanged. Legacy and missing-data cases retain their conservative guard.
- Added regression coverage for doorway interpolation, wall rejection and stale layout rejection. Manual native/SBS verification and mix precommit pending.


## 2026-12-07 — Open-door interior commissioning

- Added local Blender walking-height collision bake from verified near GLBs and an opt-in v2 layout, preserving exterior-only v1. Server uses 0.30 m clearance and native client holds door clips open; 3.6 m/s remains unchanged.
- Added parser/collision and client open-pose tests, unexecuted in editing environment. Actual bake, manual interior checks, mix format and mix precommit pending. Proximity-controlled doors and floor elevation remain future work.


## 2026-12-07 — Fine-tune surface movement

- Increased commissioned AI3D Earth traversal from 3.2 to 3.6 m/s following player feedback. Other layouts, diagonal normalization and collision remain unchanged.
- Updated movement regression expectations. ExUnit, mix precommit and manual verification remain pending.

## 2026-12-07 — Surface movement playtest tuning

- Doubled the commissioned AI3D surface movement speed from 1.6 to 3.2 m/s after the first player playtest; brisk game traversal rather than literal walking simulation. Orbital and legacy layouts, normalized diagonals and collision remain unchanged.
- Updated straight and diagonal movement assertions. ExUnit and mix precommit pending (Elixir unavailable in editing environment); new speed requires manual playtest.

## 2026-12-07 — Human-scale surface walking

- Commissioned AI3D Earth layouts now select a server-authoritative 1.6 m/s walking speed; orbital and legacy surface movement remain at 14 units/s. Diagonal normalization, look controls, and swept collision are unchanged.
- Added ExUnit coverage for straight and diagonal movement, orbital speed, and disabled-layout fallback. Local tests, `mix precommit` and manual walking/SBS verification pending; Elixir is unavailable in the editing environment.


## 2026-12-07 — Human-scale Earth characters

- Fit AI3D Earth attendants and remote pilots to 1.8 m, retaining orbital scale and server contact positions. Added visual bounds tests; local runtime checks and mix precommit pending.


## 2026-12-07 — Live AI3D exterior commissioning (development)

- Added explicit local server footprint contract and matching native gameplay art for all six buildings. Preserves existing terrain and shuttle contact; adjusts eye height for human-scale art.
- Exterior-only conservative collision; interiors, authoritative doors, phone SBS and LOD switching remain pending. Tests added, not executed in editing environment; manual gameplay and mix precommit pending.


## 2026-12-07 — AI3D local Continental Gateway preview

- Added opt-in Tauri dev staging for the local AI3D settlement pack and a native Earth terrain art preview; licensed GLBs remain untracked.
- Added staging checksum regression coverage. Local tests, `mix precommit`, and actual asset rendering remain pending. No authoritative collision, terrain grading, SBS or production integration changes.


- Set the new production and desktop default to `https://spacenova.info`; migrate former saved public origins, preserve custom/local origins and origin-scoped credentials, derive registration resend URL from the verification origin, provision root/www Caddy sites for fresh VPS installs, and keep release health checks independent of public DNS. Update deployment and launcher documentation and regression coverage. Existing VPS configuration and production release are unchanged by this commit; public DNS delegation, TLS issuance, canonical PHX_HOST change, full Mix/desktop tests and live login/WebSocket/email verification remain pending. Do not publish the new client until HTTPS works.

## 2026-12-05 — Continental Gateway exterior utility panels

- One control panel mounted per facility, derived from commissioned geometry, with placement proven to sit inside the server's existing cleared band so no collider or route changed. Prepared utility_box_01 now embedded and shared across three clones, with stand-in geometry when the pack has no model. 746 JS and 36 Python tests pass. Visual confirmation outstanding, including panel facing, which could not be determined without rendering.

## 2026-12-05 — Realism pass 1: server cleared, awaiting visual acceptance

- Structure commissioning confirmed healthy on the owner's imported DEM, ruling out both statically identified failure modes and indicating the brief's visibility item is stale; no server or validation change was made. Live commissioned geometry is now a regression fixture, proving approach paving, restricted-apron handling and on-pad guidance all derive correctly from the authoritative boxes and meet at the pad edge. Milestone now rests entirely on owner visual review of the landing pad plus the Mix tasks.

## 2026-12-05 — Realism pass 1: asset pipeline proven, visual review outstanding

- Pipeline now verified end to end on the real archives: inspect, convert, manifest, embed and all three client bundles rebuild cleanly. 3,041,355 bytes of 1K maps embedded across concrete, asphalt and corrugated iron, costing about +3.9 MB per bundle; utility box prepared at 4,404 triangles and deliberately unplaced. Documentation corrected to record that no archive ships ambient occlusion. The milestone now turns entirely on owner visual acceptance of the landing pad and on the Mix tasks and server commissioning, none of which has been run; no rendering or performance claim exists yet.

## 2026-12-05 — Realism pass 1: pipeline corrections

- First owner run surfaced a driver-to-Blender argument mismatch that blocked inspection, and payload sizes that correctly failed the manifest: 16-bit PNG normals at ~6 MiB per 1K map and a 6.3 MiB utility box. Both fixed by moving every map to 8-bit JPEG with a separate higher quality for linear data, forcing JPEG inside the GLB, and making the per-map allowance scale with resolution while the pack budget stays the real guard. Added the contract test that would have caught the argument bug. No change to the pad art, the client fallback behaviour or any validation that was deliberately left strict. Awaiting a clean end-to-end run and owner visual review.

## 2026-12-05 — Continental Gateway realism pass 1: landing pad slice

- Delivered the first vertical slice of the approved realism pass: a reusable, reproducible and fully offline-checkable Poly Haven architectural asset pipeline, and the arrival pad surface treatment that consumes it. Pipeline reads only the owner's four local archives, never downloads, never modifies them, and records complete provenance, CC0 licensing, checksums, dimensions, output sizes and conversion settings. Pad keeps its commissioned 84 × 84 geometry, elevation, doors, furniture and routes; all new detail is flush decal work with per-role vertical banding, shared materials, world-scaled UV tiling and instanced repeats. Per-surface fallback keeps the site fully renderable with no asset pack present, which is the state of a fresh checkout. 729 JS and 29 new Python tests executed and passing; Blender conversion, Mix tasks, server commissioning, real rendering and performance measurement all still pending on the owner's machine. Stopping here for owner visual review before the terminal, depot and inspection office exteriors; corrugated iron and the utility box are prepared but unplaced, and no NPC, mission, collision or production change was made.

## 2026-12-05 — Following the Money: scripted mission sequencing

- Resume approved SOL Chapter 02 after owner verified the planetary civilization merge. The Account Holder already runs in development (direct payment and reconnect playtested); Chapter 02 design status was stale. Add same-chapter scripted predecessor requirements with exact mission ID, authored evidence and immutable receipt, validate references and cycles across catalog definitions, and recheck under existing prologue/account locks before acceptance. Existing legacy prerequisite shape, instance identities and rewards unchanged; no schema changes. HUD prefers later completed dependency depth. Added synthetic catalog/engine/persistence regressions for missing evidence, cycles, wrong pilot, unturned-in predecessor, missing receipt and repeat acceptance. No new playable mission, no production enablement. Local Mix formatting, compilation and tests pending; Mercury Ledger requires verified Venus remote contact and Mercury terminal hand-in next.

## 2026-12-05 — Planetary civilization merge readiness

- Owner verified full tree pack and desktop forest, and reported satisfactory SBS appearance after mobile material compatibility fix. Feature branch is ahead of main with no divergence at review; no current-head CI results visible. Actual generated tree and land-cover inputs remain local; reviewed optimized tree/attributed crop snapshots may be committed together for reproducibility. Keep raw sources/caches and local DEM pair out of this commit pending separate redistribution and server/client terrain review. Full current local regression results and snapshot upload required before merge; no release or deployment. Technology/skill tree design deferred.

## 2026-12-04 — Mobile forest material compatibility

- Owner verified all six local tree pack payloads and desktop screenshot with textured forest instead of cones. Fir middle 9715 triangles with 3849 retained twig triangles; verified PNG 159647 bytes. SBS screenshot shows persistent white near/middle-looking trees among correctly colored distant forest. Root cause not yet confirmed. Low-power tree mesh path now uses one decoded base-color texture via MeshBasicMaterial, retaining original texture transform, vertex colors, cutout alpha, culling, depth and fog without PBR/specular/normal-map lighting. Reject any part without a decoded color map before allocating mesh batches, allowing whole-model impostor fallback. Log installed mobile species/tier and texture dimensions; dispose replacement materials separately from shared source textures. Desktop path unchanged; no asset regeneration required. Added three material regression tests, not executed here. Real S21 verification and performance measurement pending; if white remains investigate texture upload/decode and material source. No merge/deployment.

## 2026-12-04 — Species-weighted middle geometry budget

- Owner's material-preserving fir build reached 9715 triangles (5500 requested) and failed the pre-export 6000 cap. Permit up to 12000 actual middle triangles in Blender, GLB validation and renderer; 4 MiB middle GLB limit with matching base64 length check. Keep existing distance and instance limits. Allocate actual per-species triangle cost against existing 1536000 desktop / 288000 SBS middle triangle budgets; unknown mesh reserves 12000, available impostor fallback costs 4, overflow transitions to crossed planes. Retain strict foliage, UV, static, byte and primitive checks. Added regression tests for observed fir count and weighted planner. Actual fir export, complete pack, Python/JS suite and desktop/SBS visual/performance verification pending. No merge/deployment.

## 2026-12-04 — Preserve conifer crown during middle LOD reduction

- Owner's fir middle export lost the twig primitive entirely (only bark/dead branches exported); validator correctly rejected it. Added material-aware middle optimization: 5500 target within existing 6000 hard cap, reserve 70% where possible for foliage, isolate used material faces on copied meshes, sample whole connected foliage islands across height strata, otherwise collapse separately, reject empty parts or lost UVs, export all selected parts. No near model changes; previous sparse near appearance still needs separate review. Added optional --reuse-cache to reuse previously validated PNG/GLB middle assets so owner can skip successful pine, and avoid rerendering existing validated PNGs. Added three pure-Python budget tests. Actual Blender geometry preservation, fir export, full pack and in-game visual/performance tests remain pending. No merge/deployment.

## 2026-12-04 — Middle tree export triangle floor

- Owner's pine middle export passed texture and foliage checks but reported 4986 triangles / 1916072 bytes, above original 2000 hard cap. Keep 1900 requested collapse target; allow actual validated middle mesh up to 6000 triangles in importer and renderer, rather than removing foliage to force a ratio. Reduce mid instance caps from 384 to 256 desktop and 72 to 48 SBS; distance thresholds unchanged. Explicit active-scene-only GLB export and remove temporary impostor scene before exporting; previous exact triangle discrepancy not established. Log actual/requested mesh count and cache validated PNG before middle validation. Added two mocked budget tests; no Blender rerun or GPU profiling here. Maximum middle triangle workload 1536000 desktop / 288000 low-power; requires performance verification. Existing near pack unaffected.

## 2026-12-04 — Extend natural forest visibility and diagnose incomplete packs

- Owner desktop screenshot shows sparse dark near conifer silhouettes and extensive procedural cones. Actual full LOD pack generation/loading not yet confirmed. Widened desktop near/mid/cross to 250/700/1200m, far to selected view up to 4000m, caps 96/384/1400/6500. SBS 110/300/600/1450m, caps 12/72/420/1400. Vegetation now receives actual selected terrain tiles instead of default 3-ring pool. Stable far sampling prevents all distant capacity being spent on nearest slopes. Lowered textured cutout alpha threshold to .28 and modestly brightened foliage only to preserve thin needles, with no claim this repairs source silhouette/decimation. If mesh fails but impostor exists use textured crossed planes rather than cones; report missing pack and load errors. Added offline --check command and JS regression tests for expanded ranges, far sampling, pack status and material handling. Full model geometry still limited to 15k/2k per instance; higher total GPU budgets require profiling and desktop/SBS verification. Source asset silhouette selection and possible material-aware decimation still pending. No new asset generation, runtime testing, merge or deployment performed here.

## 2026-12-04 — Textured Earth forest distance tiers

- Owner verified pine (14000 triangles / 7538860 bytes), fir (13999 / 4556756), fir UV recovery with 75670 corners and zero third component, and both rendered in desktop screenshot. Screenshot shows sparse dark near foliage and abrupt procedural silhouettes; SBS remains unverified. Added separate offline LOD generator reusing verified near cache, generating <=2000-triangle middle GLBs at 256px maps and rendering 512px transparent orthographic impostors from the source LOD2 before decimation. Separate Blender CPU render scene, real original foliage alpha, coverage check, bounded PNG/GLB payloads, atomic generated module. Desktop tiers 110/250/500/1600m caps 24/96/700/3500; low power 65/125/250/950m caps 6/24/180/1000. Two crossed planes (4 triangles) then viewer-facing plane (2); shared per-species texture, alpha test, depth writes, fog, fallback if missing, disposal. Near unchanged; actual mid appearance, Blender render, memory and SBS performance pending. Added Python command/header and JS geometry/yaw regressions; no new tests executed here. No release packaging or server changes.

## 2026-12-04 — Recover original fir UV attribute

- Owner's Blender 4.5.17 preparation reached fir after pine passed the foliage checks; fir reports no native UV layer but has UVMap CORNER/FLOAT_VECTOR. Recover on copied mesh by reading three-component per-corner coordinates, preserving first two components exactly (including out-of-range tiling), creating native UVMap, setting active render layer, verifying read-back and logging maximum third component. Never re-unwrap or change the original blend; fail closed on missing, wrong-size, non-finite or degenerate UV data. Three pure-Python coordinate regressions added. Actual Blender attribute conversion, fir export and visual fidelity remain unverified here. No runtime/server changes.

## 2026-12-04 — Blender 4.5 foliage alpha export

- Owner confirmed Blender 4.5.17 pine optimization and supported KHR_texture_transform validation, but export had no textured MASK material. Inspection identifies separate original twig diffuse and alpha PNGs for pine/fir. Explicitly wire those original maps to the copied Principled material; use documented ROUND alpha node in Blender 4.2+ and legacy CLIP for 4.1. Preserve source UV/mapping chain, ensure active material output, double-sided foliage, and require actual PNG alpha-channel header in exported twig texture. Report exported materials and source attributes if UV layers absent; preserve each validated GLB in local cache even if the other specimen fails. Original files unchanged. Pine/fir Blender 4.5 rerun and visual verification pending; exact source shader graph and fir UV availability on 4.5 not yet verified. No server or renderer change.

## 2026-12-04 — Tree GLB export compatibility

- Owner's Blender 4.1.1 export reduced pine to 14000 triangles successfully, but 1K GLB exceeded byte budget and 512px export was rejected by overly broad required-extension/skin/animation check. Explicitly disable Draco, skins and morph targets, simplify expensive optional foliage BSDF lobes, and allow only built-in Three.js material/UV extensions without extra decoders. Keep static mesh, image, triangle, byte, primitive and foliage validation. Report actual required/used extension names; unsupported formats remain rejected. Four synthetic GLB tests added. Exact cause of previous export not known because old validator combined three conditions and discarded temp file. Actual rerun, appearance and tests not executed here.

## 2026-12-04 — First automated Poly Haven near-tree export

- Owner verified WorldCover import (54.91% tree cover, SHA256 83ce98c8d9f4133f0f263805bcf195e2b9aede9cc53a044f3a40e59ae58af18e), 696 JS tests and 724 Elixir tests with zero failures, and Blender 4.1.1 inspection of both original archives. Selected complete pine b LOD2 (267343 triangles) and fir c LOD2 (31512) rather than multi-million-triangle originals. Added headless local preparation with UV-preserving decimation target 14000, 1K textures (512 retry if over byte budget), scalar roughness, foliage alpha clip and strict GLB validation before embedding. Original files untouched; no network or AI3D runtime dependency. Two command/selection tests authored; actual Blender export, foliage material compatibility, asset budget, GPU and new test execution pending. This produces near models only; textured mid/far variants, geographic species refinement and packaging remain separate work.

## 2026-12-04 — Inspect local Poly Haven Blender tree sources

- Owner has downloaded the 4K pine/fir Blender ZIPs. Added read-only inspection command that validates archive paths and expanded size, extracts once to a SHA256-addressed local cache, runs headless Blender with autoexec disabled, and reports mesh names, collections, parents, world-space bounds, materials, UVs, modifiers and image sizes. Defaults match owner's Downloads filenames. Three Python archive safety tests authored. Actual archives are only on owner's machine; inspection, tests and optimization not executed here. No generated assets committed, no runtime or release changes. Next select complete specimens from report, then automate texture resizing, optimization and GLB validation.

## 2026-12-04 — Geographic tree placement and distance-tier rendering

- Owner approved distance tiers and Poly Haven tree art. Added local WorldCover 2021 v200 crop importer (20 m cells, arrival AEQD, source attribution and checksum), deterministic forest-class placement, slope/settlement exclusions, pine/fir regional art heuristic. Replaced single-cone forest with instanced multi-tier geometry and nearest-first LOD budgets, position updates every 12 m and bounded tile cache. Added optional embedded optimized Poly Haven GLB import (single specimen, <=15k triangles, <=8 primitives and 8 MiB per file), self-contained parseAsync path for desktop and SBS. Without prepared models, near and medium use layered procedural geometry; far uses very low-poly geometry, not yet textured billboards. WorldCover absent uses explicit procedural preview. Species and canopy density are not verified; LANDFIRE refinement remains pending. No release workflow changes, collision or server gameplay changes. Three Node tests authored; real COG import, actual GLB optimization, shader/render performance, Node/Mix suites and manual SBS verification pending.

## 2026-12-04 — Poly Haven metadata compatibility

- Owner's first material setup failed with KeyError 'diff'. Corrected API channel labels to Diffuse, nor_gl and Rough (as used by Poly Haven's download UI); retain explicit legacy aliases and report available channels when missing. Cached metadata remains reusable. Added five offline Python regression cases for real-schema labels, legacy aliases, missing channels, OpenGL-only normals and host restrictions. Actual endpoint JSON could not be retrieved in the editing environment; live setup and GPU verification remain pending.

## 2026-12-04 — Earth terrain material vertical slice

- Owner reports continuous atlas tests passed and requests higher visual quality. Added optional build-time Poly Haven CC0 1K grass/rock diffuse, OpenGL normal and roughness maps, verified against upstream size/hash metadata and cached locally. Generated module embeds bytes in both native and restricted headset bundles; no runtime internet dependency or server/proxy changes. One shared terrain material uses world-coordinate triplanar slope blending, normal perturbation, roughness and distance fade; low-power mode uses two planar diffuse maps only. Missing/failed pack retains original vertex colors. Release server/Windows/Linux build jobs prepare the material pack; local developers explicitly run the setup script. Source metadata is cached, not yet pinned to a reviewed release manifest. Three JS tests authored; actual downloads, GPU shader compilation, desktop/SBS visual/performance and full local suites not verified here. No terrain geometry, collision, movement, story, DEM, vegetation or atlas changes. WorldCover, imagery, additional materials and texture compression remain later work.

## 2026-12-04 — Continuous planetary atlas and commissioned settlement markers

- Owner requested removal of the square atlas navigation limit and settlement markers. Unified the live atlas around a single 2:1 geographic viewport, wrapping longitude, clamping at poles, cursor-anchored wheel zoom from settlement scale to whole Earth, with a single cached L1 overview and reprojected local terrain overlay. Crop raster draws at close zoom; outside verified coverage is coarse overview only. Continental Gateway appears when commissioned public facility roofs exist; close zoom displays actual roof footprints and public/restricted labels, with a settlement shortcut. Future uncommissioned settlements not advertised. Existing minimap, movement, terrain stream, quests and server authority unchanged. Global raster is still low-resolution L1; higher-resolution regional streaming and additional settlements are separate milestones. Five JS tests authored; local Node/Mix and manual verification pending.

## 2026-12-04 — Planetary danger design proposal

- Owner requested planetary dangers alongside depot shutter work. Documented protected public arrival routes, terrain warnings, later weather/exposure and region-specific wildlife, planet-specific protection research and recoverable progression. First suggested runtime slice is read-only warning telemetry; damage, player health, gear, rescue and hostile spawns require separate approval. No runtime changes in this documentation commit.

## 2026-12-04 — Sealed freight depot cargo shutter

- Owner's in-game screenshot shows the restricted depot facade and hazard markings, but no loading door. Added a centered 16-by-13-unit decorative sealed cargo shutter with reinforced frame, segmented slats, amber trim and red closed indicator. Derived from the full pad-facing wall and verified roof footprint. No new opening, access permission, collision, protocol, quest or NPC changes. Two focused facade regression tests authored; local Node tests and matching desktop/SBS rebuild/playthrough pending.

## 2026-12-04 — Freight Inspection Office functional interior

- Owner reports site approach tests pass at 6216c10. Commissioned first office reception counter and records workstation with immutable server-owned furniture footprints and swept collision; legacy conflicting poses recover through the existing path. Existing office entrance and central aisle stay clear; desk detailing, low-profile floor and overhead light strips derive from bounded public boxes in the shared client renderer. The existing Rust relay already projects kind and box fields, so no Rust change is needed, but matching current client is mandatory. No Elias spawn, dialogue, quest activation, new room, real lighting source or production enablement. Authored one Core integration test and three JS tests; local Mix formatter, tests and native/SBS playthrough remain pending.

## 2026-12-04 — Continental Gateway site approaches

- Owner reports Mix and JavaScript suites passing after the facade formatter correction (809c32f). Added public entrance-derived paving, colored edge/guide markings and a restricted freight apron using only current canonical facility wall/roof boxes. Existing 84-unit pad, collision, doors and terrain remain unchanged; no freestanding noncolliding clutter. Shared desktop/SBS rendering and existing layout disposal; no new network fields, Rust changes, NPCs or quest progression. Three focused JS tests authored. Visual facade and path review, complete local test suite and native rebuild remain pending.

## 2026-12-04 — Continental Gateway exterior detailing

- Owner reports taller buildings look good in desktop and SBS. Preserved surveyed footprint, wall collision, entrances, berth and quest contracts. Added canonical facility ID to existing bounded public box projection through JS and Rust, and shared client-only facade styling: distinct civil/industrial finishes, plinths, cornices, panel seams, opaque glazing-style panels and local pad-facing signs. Details derive from each authoritative wall segment and remain flush; no fake walkable window opening or solid furniture. Geometry and sign resources released on layout replacement. First exterior pass only; no NPC, true window apertures, paths or furnishings yet. Chapter 3 Supply Line remains design only and follows completed/playtested Chapter 2. Tests authored, no local execution or native build; matching server/client rebuild and desktop/SBS check required.

## 2026-12-04 — Structure scale and walking collision follow-up

- Owner reported all previous automated checks pass, buildings visible but too short and apparently noncolliding. Existing surface eye is 2.6 - (-4.75) = 7.35 units above ground, with ~8.5-unit character models. Increased terminal/depot/office heights to 18/24/16, door width to 6 and conservative wall clearance to 1.5 units. Footprints, transport and restricted depot unchanged. Runtime now recovers blocked Earth poses before walking, not only on restore. Shared camera avoids interpolation across collision walls; no client movement authority. Existing live collision hook already used the canonical arrival location; exact cause of reported pass-through is not yet proven. Added commissioning test exercising actual StationInterior.step, height test and camera sweep regression. Native client/phone rebuild and manual wall/door test required. No local Mix or Node execution here; production disabled.

## 2026-12-04 — Formatter-compatible integration checks

- Owner reported 3/3 new Core layout tests and both new JS geometry tests passing at 1a2b87f. Mix precommit stopped on two blank-line formatting differences; JS suite reported 661/673 with twelve source-text assertions failing after the repository-wide HEEx/Elixir formatter cleanup. Corrected only whitespace-sensitive test patterns and the two exact formatter differences; retained event names, argument patterns, control IDs, hidden attributes and remaining assertions. No game behavior changed. Full local Mix/Node suites and native playthrough remain pending.

## 2026-12-04 — Opt-in Continental Gateway structure commissioning

- Owner verified revised imported-DEM geometry and full Mix precommit (419 Core, 175 SpaceNova, 124 Web; 718 tests, zero failures) at 9d03d96. Added development-only SPACENOVA_EARTH_STRUCTURES=1, startup-built immutable surveyed wall/roof layout, server walking swept collision and legacy blocked/depot checkpoint recovery to existing shuttle arrival. No production enablement, NPCs, story objectives or new assets.
- Earth map public snapshot emits only bounded geometric boxes derived from the same collision walls, plus overhead roofs. Shared desktop/SBS renderer consumes these boxes and disposes replaced geometry. JS and Rust LAN relay explicitly project only geometry fields, not arbitrary nested state. Rebuild matching server/desktop/phone assets; old clients can omit geometry so do not enable on public servers. No runtime hot-switch supported. Three Core and two JS tests authored; full suite, formatter, native/Rust build and manual desktop/SBS validation not executed in editing environment. Next: private development playthrough, verify wall/door/return and reconnect; then permanent inspector.

## 2026-12-04 — Preview structure geometry and swept collision

- Owner verified imported DEM terrain tests (10/10) and full Mix precommit (415 Core, 175 SpaceNova, 124 Web; 714 total, zero failures) at b68b3d0. Renderer inspection found the actual concrete shuttle pad is 84 x 84 m, not merely the central approach. Revised unapproved survey rectangles outside the full pad: terminal 20 x 40 m, depot 20 x 40 m, office 20 x 30 m. All remain inside the deliberately graded area and existing decorative tree exclusion. No claim of new survey execution.
- Added preview-only SurfaceStructures descriptors using flat surveyed foundations, provisional heights 6/9/5 m, 0.4 m walls and 4 m terminal/office entrances; depot remains closed. Pure conservative swept horizontal collision against wall rectangles expanded by 0.4 m pilot radius. Four tests authored for geometry, doorway clearance, thin-wall sweep and approach routes. No live collision hook, scene rendering, NPC, checkpoint migration, new asset or quest changes. No invisible obstacles introduced. Exact dimensions and clearance assumptions are provisional. Formatter, tests and manual playthrough not run here. Next: validate preview, implement one shared server-to-client descriptor contract and activate matching render/collision together, with checkpoint compatibility.

## 2026-12-04 — Imported DEM survey verification and compile warning correction

- Owner verified local Copernicus DEM SHA256 adfd4aad60c5cb8d5f368a77c4454268ec8ef44ca9f7b382b03fa5246726664f and loaded the 35,675,640-byte L5 global snapshot. All three candidate surveys passed both procedural and imported builds: 20/25/16 vertices respectively, zero relative relief and zero grade in the deliberately graded pad. This is not obstacle, access or building approval.
- Imported-data compilation reported an unreachable nil branch in EarthTerrain.vertex/2. Select the lazy imported transform or procedural fallback in EarthDem using its build-time sample presence, preserving raw sampling, both existing height formulas, fingerprints and client parity. One focused callback-selection regression authored; imported and empty-data builds, focused tests, formatter and full Mix precommit not executed here. No generated assets, placements, collision or other gameplay changes.

## 2026-12-04 — Continental Gateway terrain footprint survey (planetary-civilization)

- Owner reported four settlement catalogue tests passed and pushed the separate repository formatting cleanup and whitespace-sensitive HTTPS test fix. Latest full-suite result after that fix not supplied here. Added bounded, grid-aligned SurfaceFootprint diagnostics measuring exact vertex extrema and both triangle gradients of the existing 10 m arrival terrain mesh, with provisional 10% grade and 1 m relief limits. Added three unapproved EarthSettlementSurvey candidate rectangles within the existing graded arrival area, outside the central shuttle corridor. Report identifies imported DEM vs procedural fallback and terrain data ID. No active placement, foundation grading, water/obstacle/route approval, collision, NPC, transport, migration or quest change.
- Five ExUnit tests authored for flat terrain, diagonal triangle grade, relief, invalid/missing/oversized inputs and real arrival candidate/catalogue continuity. Elixir/Mix unavailable in editing environment; focused tests, formatter and Mix precommit not executed here. Next: developer survey output, review actual footprints and walking paths, then separate authoritative collision/structure milestone.

## 2026-12-04 — Authored planetary settlement catalogue (planetary-civilization)

- Added read-only Core.Universe.SurfaceSettlements with one proposed Continental Gateway record, canonical existing Earth arrival anchor, Earth faction ID, existing orbital station/route references and three proposed facility descriptors. All facility placements are nil until surveyed; access labels express design intent only. The existing return_shuttle / Earth Shuttle Attendant is referenced, not replaced. Elias Mercer remains a proposed contact, not spawned. No city generation, render geometry, collision, dialogue, quest activation, transport change, migration, assets or dependency.
- Four ExUnit tests authored for anchor/faction identity, facility uniqueness and unplaced status, existing development shuttle/attendant continuity and unknown IDs. Elixir/Mix unavailable in editing environment; focused tests, Mix precommit and manual verification not run. Next: verify catalogue on developer machine, then survey safe local footprints and authoritative collision before placing facilities.

## 2026-12-03 — Developer Earth terrain setup

- Added cross-platform Python setup wrapper over existing local Copernicus and global NOAA importers, with explicit license acceptance, client-only mode, local paired-data fingerprint verification, optional expected server hash, existing immutable pack validation, cached downloads and offline mode. Uses isolated existing numpy/rasterio environment; no new runtime dependencies, data files, OS package installation, automatic app build or server startup. Invalid existing packs are not overwritten; local repair requires explicit flag. README and both import guides document host/client paths, environment and rebuild requirements.
- Three standard-library unittest cases authored for local pair, offline cache and pack corruption. Full setup/download, Windows/Linux integration and Mix precommit not executed here; host/client terrain parity and native rebuild must be verified by developers.

## 2026-12-03 — Global Earth surface atlas

- Owner requested panning across the entire globe, after excessive local pan exposed blank space. Local atlas opens near pilot at 8 km span; edge margin capped at 5% per axis, full region reset retained. Added World map mode and zoom-out transition at local maximum span. Global equirectangular map wraps longitude, bounds latitude, and supports pan/zoom, approximate geographic pilot marker and shuttle; Center on me / Shuttle return to detailed local relief. Explicit mode transition, not continuous high-detail globe zoom.
- Loads 24 verified L1 ETOPO tiles using existing authenticated, serial rate-limited terrain stream shared with the temporary preview. Cached 720x360 elevation-only raster, no extra requests while panning. Cancel on local transition/close, retry on failure, channel-scoped cache. Global coverage is coarse visual geography, not a water mask or authoritative movement terrain. Local-to-global marker uses approximate spherical inverse from existing 45N/110W anchor; no change to server coverage, collision, routes, or assets.
- Updated local pan regression and authored four global map math/raster tests; no repository suite, Mix precommit or native visual test executed here. Requires configured global terrain packs at level 1 or higher.

## 2026-12-03 — Grab-and-drag surface atlas at every zoom

- Owner requested free click-and-drag map panning. Changed the visual camera center bounds from whole-viewport containment to center-within-coverage, allowing panning even at the initial 16 km full-region zoom. Outside the verified terrain raster remains blank with a coverage outline; full-region reset still fits the complete map. Window-level drag move/release and guarded pointer capture support native WebKit; cancellation, blur and modal close release the gesture. No movement or terrain authorization changes.
- Updated pure tests for the new bounds and full-region drag, marker movement, and reverse drag. Repository tests, Mix precommit and native visual verification not executed here.

## 2026-12-03 — Surface atlas signed-zero correction

- Owner ran targeted atlas tests: three passed, full-region clamp failed because JavaScript returned negative zero for a centered coordinate. Canonicalize clamped zero coordinates to positive zero and add opposite-quadrant and negative-zero regression assertions without weakening equality. No coverage or gameplay changes. Full repository tests, Mix precommit and manual atlas verification pending.

## 2026-12-03 — Clickable Earth surface atlas and shuttle navigation

- Owner verified the compass/minimap visually and requested a scrollable expanded map for exploration and returning to the shuttle. Clicking the minimap opens a native modal, full 16 km local relief extent initially; drag pan, wheel cursor-anchored zoom (1–16 km span), keyboard arrows, zoom buttons, center on pilot/shuttle/full region, Escape close. Live server pose marker and heading, verified return attendant at (0,0), straight-line guide and bearing/distance (also on minimap caption). No claimed safe path or additional invented landmarks. Shares cached 50 m relief raster, no extra terrain requests.
- Opening releases walking/mouse steering, modal suppresses gameplay shortcuts and automatically closes if valid surface pose is lost or orbital atlas opens; no new movement commands or automatic travel. Four pure Node tests authored for bounds, pan/zoom and shuttle bearing. No repository suite or Mix precommit run here; native modal interaction, visual placement and input regression remain to be verified. Current map is local only, not the full globe or SBS phone.

## 2026-12-03 — Surface compass and local relief minimap

- Added a native-only, read-only Earth surface HUD: EQ-inspired scrolling compass (15-degree ticks, cardinal/intercardinal headings, fixed center and numeric bearing), north-up player-centered 2 km-wide relief minimap, heading arrow, 500 m grid/scale, actual local east/north offsets and arrival pad marker. Uses verified server-owned pose, matching terrain fingerprint and the same local elevation sampler. No water classification or invented roads/points of interest. One cached 320-square 50 m relief raster and 10 Hz canvas draw; no extra requests or movement commands. Hide outside joined Earth surface or while Atlas open. Existing space minimap and SBS phone unchanged.
- Four Node tests authored for yaw convention/wrap, projection, surface/connection/fingerprint gates and missing relief data. No repository tests or Mix precommit executed here. Native visual placement, performance and manual surface/orbit transition require verification. No change to gameplay coverage, terrain source or collision.

## 2026-12-03 — Adjustable local planetary surface view distance

- Owner reported insufficient forward visibility on Earth. Existing surface fog was opaque at 1,450 m, camera far at 3,000, and tile pool radius three 500 m cells. Added native Earth arrival Surface view distance preference (Short 1.5 km, Medium 2.5 km default, Long 4 km), synchronized camera far/fog/ring, device-local persistence and low-power short fallback. Restore orbital/interior far 3,000 and preserve near 0.1; no server authority, terrain source, travel boundary, or orbital rendering changes.
- On-demand same-resolution terrain pool capped at 49/121/289 tiles, disposes unused geometry when range shrinks or local coverage ends. Nearby vegetation budget remains 49 tiles; distant terrain is ground only. Longer range can increase GPU/CPU load; no mixed LOD or global terrain integration. Existing 16 km square verified coverage still limits scenery near edges. No new assets or dependencies.
- Three Node tests authored for presets/coverage, preferences and clip restoration. No test suite or Mix precommit executed here; live native desktop/SBS performance and visuals require manual verification.

## 2026-12-03 — Planet-specific research expansion (planetary-environment)

- Owner requested expanding the existing research specification with independent Mercury, Mars and Venus technology and manufactured equipment requirements, treacherous expedition hazards and reusable expansion technologies. [Research and technology](docs/story/RESEARCH_AND_TECHNOLOGY.md) revision 0.2 preserves the original ten foundation nodes and adds 78 proposed dependency nodes (88 total), covering shared planetary engineering, mobility, rescue, solid bodies, remote giant-planet operations, industry, habitats, medicine, agriculture and defense.
- Documented explicit body/region/route/gear authorization, exposure and endurance, independent research versus manufacture versus operation, non-landable giants, and preserved existing Earth shuttle and fatal personal-ship collision. Exact ratings, recipes, balance, facilities, legal and recovery policies remain for review. Mercury thermal protection remains first proposed research slice; no automatic campaign unlocks or runtime content.
- Checked all 88 proposed technology IDs for uniqueness, reference resolution and graph acyclicity with a document-generation validation. Documentation only; no runtime code, assets, migrations or tests changed, no Mix/precommit or gameplay verification performed for this change.

## 2026-12-03 — Globe-wide traversal foundation (quest_engine)

## 2026-12-03 — Native Earth terrain preview and request scheduler

- Owner reported all 644 JS tests pass, including all five spherical terrain tests. Existing module-type and animation binding warnings are nonfatal and outside scope.
- Added serial TerrainTileStream using existing authenticated world channel; info validation, max eight tiles per server-advertised batch, 550 ms spacing, stale revision/key rejection, cancel on close/region change and bounded 64-tile cache. Native Earth arrival HUD has opt-in Earth terrain preview with six root-face globe tiles or L5 arrival-region radius query (250 km, budget 64). Separate static WebGL preview, elevation-only colors, no movement authority or change to local terrain. Meshes disposed on mode switch/close; separate renderer disposed on close. No new routes/dependencies, automatic ground streaming, mixed-LOD seams, geographic water mask, collision or SBS changes.
- Four Node tests authored for channel scheduling, validation, cancellation, and invalid batches; no live native preview or repository test execution here. Manual native build/preview and channel delivery verification pending. Next: verify preview and decide high-resolution terrain provider/ground mesh integration; coarse terrain cannot substitute for local DEM walking collision.


## 2026-12-03 — Client spherical terrain geometry foundation

- Owner verified the running TerrainStore request returns 4,356 decoded bytes. This is a direct GenServer smoke test, not yet a native channel/playtest. Added planetary_terrain.mjs: validated little-endian tile decode, shared triangle sampler, cube-sphere vertex projection, camera-relative east/up/south frame, outward triangle winding and Three.js BufferGeometry adapter. Same-level seam vertices use the same projection; radial normals are approximate. Treat EGM2008 elevation as radial offset for visual preview only until datum policy is implemented.
- Added conservative radius query (levels 0–5, explicit tile budget) and bounded revision-scoped LRU for decoded samples (default 64 entries, max 512). No network scheduler, active GPU mesh pool, mixed-LOD stitching, land/water classification, collision integration or live scene changes. Existing local terrain and all generated assets remain untouched.
- Five Node tests authored for signed decoding/interpolation, shared tile/face seams, local frames and outward winding, radius bounds and LRU revision/batch behavior. Tests not executed here; user verification pending. Next: wire channel request scheduling and render a visual-only terrain preview before surface movement integration.


## 2026-12-03 — Optional supervised coarse terrain delivery

- Owner verified actual pack snapshot {5, 35675640, 36}, EGM2008 arrival 2383.21 m, Ottawa 69.24 m, Everest 6215.92 m and Pacific -4449.71 m. Coarse interpolation is not summit-grade elevation or walking collision.
- Added optional SpaceNovaWeb.TerrainStore supervisor child, enabled via SPACENOVA_TERRAIN_PACK_DIR (ignored in test). Failed load logs and leaves terrain disabled without preventing ordinary gameplay. The existing authenticated WorldChannel terrain_tiles request provides info or version-checked batches of up to eight explicit public Earth tile keys, base64 encoding, 500 ms per-channel rate limit and no runtime disk access. Public elevation queries grant no movement permissions. Rate limit is per channel, not a production per-account/global egress quota; before public deployment add shared rate limits and measure load. Client renderer not wired; no automatic proximity selection yet.
- Three Web tests authored for disabled store, encoding, stale/invalid/oversized/duplicate requests. New tests, channel integration, Mix precommit and live client delivery not verified here. No asset, migration or movement boundary changes. Next: exercise supervised store with actual packs, test channel transport and build Three.js spherical mesh and bounded visual cache.


## 2026-12-03 — Verified coarse terrain pack snapshot

- Owner reported the corrected importer self-test and real NOAA import succeeded: 8,190 tiles, 36 packs, 35,675,640 raw bytes, zero no-data samples; revision etopo2022-v1-60s-cube-bilinear-v1-9d27d4b8ea8e76977e2988bca667d7c8fa68b927355feffcddd6b4875a7fd08e.
- Added Core.World.TerrainPacks and SpaceNovaWeb.TerrainPackLoader. The explicit loader uses existing Jason, validates complete manifests, fixed filenames, sizes and SHA256 before publishing a shared immutable binary snapshot. Hard 64 MiB raw payload budget; levels above 5 exceed it and are refused. Lookup slices verified binaries by tile offset without disk or network I/O; no per-pilot copy intended. This is a coarse dataset snapshot, not the future high-resolution dynamic tile cache. No automatic startup integration, route, rendering, collision, migration or new dependency.
- Three Core tests authored for offsets, pure lookup after file deletion, bad coordinates, corruption, missing pack, invalid manifests and budget. Tests and mix precommit not executed here; local real pack load and manual playthrough pending. Next: verify pack samples on owner machine, then connect supervised shared snapshot and bounded tile delivery to client. Preserve all local Copernicus/Mara assets.


## 2026-12-03 — ETOPO compound CRS compatibility

- Owner downloaded the 444 MiB NOAA source but the metadata gate rejected it before conversion. NOAA documents horizontal EPSG:4326 and vertical EPSG:3855; the importer now accepts their compound EPSG:9518 in addition to plain EPSG:4326. The exact local metadata has not yet been inspected, so the suspected CRS mismatch is not confirmed. Raster band count, dimensions and affine geometry checks remain strict; errors now report actual CRS, dimensions, transform and bounds. Added metadata self-test for both valid CRSs and invalid CRS/shape/transform. No changes to tile format, datum, existing assets or runtime. Real import and repository tests remain pending.


## 2026-12-03 — Offline global ETOPO pack importer (planetary-environment)

- Owner reported all canonical elevation sampler tests pass. Selected NOAA ETOPO 2022 v1 60s ice surface as coarse global relief; WGS84 horizontal, EGM2008 heights. Added offline Python importer with fixed cube-face projection, periodic bilinear source sampling, no-data encoding, immutable per-level/face binary packs and SHA256 manifest. Default levels 0–5; no source or generated pack committed. See docs/story/EARTH_GLOBAL_IMPORT.md for source, format, command, storage and limitations.
- Synthetic self-test authored for cube edges, adjacent tiles, parent-child parity, antimeridian, missing data, pack offsets and hashes. Real NOAA download, synthetic test execution, Mix/JS suites and manual playthrough not performed in this editing environment. No runtime behavior, asset, dependency, migration or movement boundary changes. Existing Copernicus arrival remains untouched. Next: verify local import and create bounded, validated pack reader; then client/server integration.


## 2026-12-03 — Canonical elevation tile sampling (planetary-environment)

- Owner reported all tests passed for explicit local coverage. Added SurfaceCoordinates.tile_position/2 and Core.World.PlanetaryTerrain.sample/5 for sparse quadtree-addressed elevation sampling. Each tile is a 33 × 33 vertex grid with shared boundary rows/columns, row-major signed little-endian int32 decimetres (4,356 bytes), no-data sentinel -2147483648, explicit revision and vertical datum, and a fixed triangle diagonal. The lookup must return already available immutable data; no runtime network access, fallback or water inference. Malformed, stale or unavailable tiles fail closed. Input pilot altitude does not change elevation.
- Four Core tests cover addressing/outer edges, both interpolation triangles, negative elevation, missing or incompatible data, and lookup across cube faces/poles/antimeridian. No real global tiles imported, no global client mesh or collision integration, no local asset changes, no boundary removal, no dependency or migration. Shared seam vertices must be generated consistently by the future offline importer; datum conversion and land/water classification remain pending. Mix and repository tests not executed in editing environment; owner verification pending.
- Next: select and verify a global coarse elevation source, build an offline tile importer and bounded store, then connect client mesh sampling and surface movement only after actual dataset coverage, seam parity and checkpoint migration are verified.


## 2026-12-03 — Explicit local terrain coverage (planetary-environment)

- Owner's local grep confirmed the original 16 km footprint and local tile renderer. Added explicit EarthTerrain.sample/2 and mirrored terrainSample client contract; unsupported locations return terrain_unavailable (Core) or null (JS). Earth walking now checks both endpoints before grade evaluation; room and render extent derive from each side's local coverage constant. Retained the DEM interpolation halo and existing raw interpolation semantics for mesh normals. This is a local safety prerequisite, not global elevation, new traversal, or object collision.
- Added one Core and one JavaScript regression test for supported edges, unsupported coordinates, and zero-distance out-of-coverage walking. Tests and mix precommit not executed in the editing environment; owner verification pending. Generated DEM payloads and unrelated assets unchanged. Next: canonical-address global provider and verified data coverage, then spatial obstacle collision.


- Owner confirmed real Copernicus terrain loads and requested a fully traversable Earth with radius-limited rendering instead of a bounded 16 km square. Core.Universe.SurfaceCoordinates now supports great-circle displacements in metres, reference-sphere distances, and conservative spherical-cap quadtree queries across all six cube faces with explicit tile budgets. Tile selection is independent of the size of the planet. Four Core tests cover crossing cube-face seams, the antimeridian and a pole, radius coverage, coarser levels, and budget/invalid-input rejection.
- This is a pure coordinate and tile-selection foundation, not yet live movement or terrain streaming. The existing EarthArrival room bounds, imported DEM, shuttle, local checkpoints and renderer are intentionally unchanged. Do not remove the local bounds while the local DEM clamps its samples at the edge. No edits to locally generated elevation payloads, no schema change and no new download.
- Proposed next vertical slice: versioned global terrain provider using NOAA ETOPO 2022 as coarse land/ocean coverage, refine land with Copernicus tiles on demand, use a shared vertical datum and explicit missing-data/coastline policy. Persist canonical planetary address and heading (including transport across changing tangent frames), migrate existing local checkpoints with the actual region projection, preserve the arrival site as authored content, then connect server movement and Three.js camera-relative tiles with a bounded cache and seam-safe LOD. Server simulation and visual radius are independent; use suitable ground/water/air modes. No claims of global walkability until integrated and tested. Mix and full checkout unavailable; new tests and mix precommit not run. Owner reported previous real DEM import/test success; new milestone verification pending.

## 2026-12-03 — Copernicus elevation importer (quest_engine)

- Owner approved moving from fictional terrain to geographic elevation after confirming hills and forests rendered. Added scripts/import_earth_dem.py, paired Core/client elevation payloads, shared signed-decimetre grid interpolation, level-pad grading, terrain fingerprints, client mismatch warning and walking gate, and source attribution. The original region, taxi, saved horizontal poses and authoritative terrain-grade rules remain unchanged. See [EARTH_DEM_IMPORT.md](docs/story/EARTH_DEM_IMPORT.md).
- Default remains procedural revision 2 until the local import succeeds; imported revision 3 uses four public Copernicus GLO-30 tiles near 45° N, 110° W. No real source data committed: editing environment DNS failed. Synthetic four-tile reprojection/encoding check passed; one Core and two JS tests added, old procedural fixtures isolated from imported terrain. Full repository tests, mix precommit and real DEM playtest not run. No migration, global streaming, LOD, real vegetation data or production rollout. Generated files are tracked build inputs: stop server/client, regenerate both and rebuild together; mismatches require regeneration. Existing surface pilots retain horizontal coordinates but walkability must be checked against new elevations.

## 2026-12-03 — Elevated Earth terrain and procedural forest (quest_engine)

- Owner confirmed vertical mouse look works. Earth arrival site now uses fictional procedural elevation revision 2, preserving the existing 16 km square walkable bounds, orbital berth, shuttle and local X/Z checkpoints. Core.World.EarthTerrain and the mirrored JS sampler interpolate the same 10 m triangular height grid. A 140 m square flat area protects the arrival terminal; foothills blend into ridges reaching roughly 260 m above the local pad datum. Server walking rejects substeps above an 80% grade per movement axis and publishes derived elevation; desktop surface camera and remote pilot models follow the height field. Existing character/eye-height scale is retained. No migration or change to planetary collision, flight, or station geometry.
- Replaced the flat terrain plane with up to 49 recycled 500 m tiles (50 by 50 quads each, up to 245,000 terrain triangles). Global grid samples, consistent diagonal and edge normals/colors make neighboring tiles coincide. Only newly visible tile slots are regenerated; fog hides the unloaded horizon within the region. Height/slope-based vertex colors and deterministic instanced conifers enrich the landscape; vegetation remains decorative, with no collision, harvesting or resource authority. Low-power viewers cap the tree instances at 1,000; actual mobile/desktop GPU and frame-time performance is not yet measured. Explicitly dispose instance buffers on departure.
- This is procedural test geography, not Copernicus data or actual Rocky Mountains. No global spherical tile streaming, multiresolution LOD, async mesh worker, elevation dataset import, terrain physics/gravity, realistic scale calibration, or complete outdoor HUD. Surface elevation is derived, not persisted independently; old ground checkpoints keep their local horizontal coordinates. Future imported DEM revisions must handle changed slopes/positions. Existing instantaneous passenger checkpoint mechanism is unchanged.
- Added two Core tests and three JS tests: numeric height fixtures on both sides, steep-step denial, mesh diagonal/edge/normals/colors consistency, and deterministic vegetation away from landing pad. Fixture calculations were checked numerically; no repository test suite, Mix precommit, renderer run or manual verification executed in this environment. Owner should run mix test, mix precommit, web JS suite and desktop/SBS surface playthrough, including hills, terrain tile crossing, logout/reconnect, return shuttle and station regression.

## 2026-12-03 — Vertical mouse look in on-foot environments (quest_engine)

- Owner verified the initial Earth arrival scene and reported that station/ground mouse look only turns horizontally. Shared walking controls now send bounded yaw and pitch increments, with ordinary non-inverted mouse direction, reset on release/pointer-lock loss, and server pitch clamped to ±89 degrees. Station and surface cameras interpolate pitch; the local ship cabin retains pitch across movement frames. Ground movement remains yaw-only. Old saved poses without pitch remain valid; pitch is stored when present. No new database migration or changes to ship flight or planetary collision.
- Added one Core unit test and two JavaScript tests; extended the Earth passenger integration test and existing SBS camera assertion. Headset head tracking composition remains unchanged; LAN relay changes are outside this fix (docked viewer uses existing Phoenix path). Owner previously confirmed all prototype tests passed, Earth arrival rendered and VR connected, but the new look changes still require testing. Mix/Elixir and complete checkout unavailable in editing environment; new tests and mix precommit not executed. Desktop/VR manual vertical look, movement and reconnect verification pending.

## 2026-12-03 — First Earth surface shuttle development slice (quest_engine)

- Owner requested a playable Earth landing. Earth Transit Desk now offers a free, immediate passenger shuttle to a 16 km by 16 km flat outdoor development region. The separate arrival-region identity selects server-owned walking bounds, an open-air return attendant, and a desktop Three.js scene with a bounded pool of up to 49 nearby 500 m tiles, a low-detail ground plane, sky, fog, pad and signage. The ship remains parked in its original orbital map and berth. Return at the surface attendant is free. This is not full-Earth terrain, a descent cinematic, actual geographic elevation, or a production terrain simulation.
- MapServer authorizes transfer from the exact live contact, checks route/endpoint, changes the one playable avatar and clears held movement only after a strict saved-pose write succeeds. The existing orbital pose row stores versioned surface_region_id/surface_revision/surface_room separately from ship position, keyed by pilot/ship/voyage; return clears surface fields. Surface launch is explicitly denied, normal parked-ship flight gates remain, conversation and shared presence are scoped by playable location. Existing planetary collision and death rules are unchanged. No schema migration or fare. The previously defined multi-phase PassengerCheckpoint codec is not the live persistence format in this instantaneous prototype.
- Deliberate development compromise: Earth passenger transfers and Earth periodic pose writes execute a bounded trusted persistence callback in the shared map process to avoid stale checkpoint overwrites. This can stall Earth ticks under slow DB I/O; review async transactional lifecycle, lock ordering and recovery before production. Boarding is at the hangar Transit Desk rather than the shuttle bay; no feature flag, do not deploy this branch before verification. No global chunk addressing at runtime yet; saved local coordinates use the fixed authored region frame. Existing station walking/camera scale reused; no terrain elevation, gravity, jumping, obstacle collision or vehicles. SBS relay fields extended at JS boundary only; Rust/LAN end-to-end compatibility unverified.
- Added one Core round-trip integration test (failed persistence, proximity, preserved ship, launch/course denial and return), one database checkpoint test and one JS tile/layout test; updated closed-route and dialogue assertions. Mix/Elixir not installed and full repo not mounted in editing environment; tests/precommit not run. User must run full umbrella and client suites, then manually board, walk, log out/in, return and launch. No deployment or manual verification claimed.

## 2026-12-03 — Planet-scale surface coordinates and passenger checkpoint contract (quest_engine)

- Owner approved Earth-scale surface design and requested actual shuttle access. [PLANETARY_SURFACES.md](docs/story/PLANETARY_SURFACES.md) defines the full spherical coordinate space, proposed streaming, sparse persistence and local metre frames. Added Core.Universe.SurfaceCoordinates (cube-sphere level 14 addressing, geographic and Cartesian conversion, local offsets, validation and JSON codec), SurfaceRegions (planned Earth arrival endpoint), and Core.World.PassengerCheckpoint (versioned structural contract, distinct from orbital ship pose).
- SurfaceTransit now verifies its planned destination; boarding remains uncommissioned. Provisional Earth port anchor and initial content radius are design assumptions, not a terrain size limit or approved location. No terrain generator/scene, live surface movement, durable trip writer, authority integration, taxi transfer or migration. Existing personal-ship collision rules and refinery unchanged.
- Six Core tests authored; Mix/Elixir unavailable; no tests run or manual verification of this milestone. Complete durable lifecycle, actual destination terrain, movement and round-trip recovery before commissioning. Prior Earth refinery playtest was positive per owner.

## 2026-12-03 — Earth industrial refinery interior (quest_engine)

- Owner approved a distinct forward refinery base. [FORWARD_REFINERY_BASE.md](docs/story/FORWARD_REFINERY_BASE.md) revision 0.1 records the Earth-first room graph, dimensions and verification plan. Previous Earth berth regression passed per owner; owner observed shared Green Starbase geometry in-game.
- Earth selects an independent server-side industrial layout and matching Three.js builder: hangar, corridor, operations, cargo, processing, transit office and shuttle bay. Preserved existing spawn and transit contact, isolated old incompatible saved interior poses to the default hangar spawn; docked ship, space collision, campaign, Mercury and Green Starbase unchanged. Industrial scenery only, no boarding or machinery simulation. Client scene switching clears previous geometry/camera state and filters foreign attendants.
- Two additional Core tests and three JS tests authored, including layout parity and Earth dock/walk/launch integration. Tests not executed; Mix unavailable and full repo not mounted locally. Desktop playthrough required; SBS relay compatibility not verified. No migrations or deployment. Mercury migration and functional taxi remain separate next milestones.

## 2026-12-03 — Earth forward-base berth and taxi preparation (quest_engine)

- Owner selected Earth rather than Mercury for the first passenger surface route. Opened Earth in the canonical dockable station list, preserving Mercury, all other closed berths, existing collision/damage, five-second hold and launch geometry. Reused existing interior geometry and added a local Earth Transit Desk at x=14, z=30 in the main hangar; enquiries only, no boarding/fees or starbase kiosk authority. Updated desktop station name and arrival guidance.
- Added Core.Universe.SurfaceTransit with solid-body capability and one planned, uncommissioned Earth route. It refuses boarding and does not activate a transfer. The endpoint is a proposed identifier, not a live map. Durable pilot location, passenger lifecycle, surface scene and actual return trip remain unimplemented.
- Updated station catalog, attendant and client identity tests; added two route tests and one desk test. No migration, production deployment or manual gameplay verification. Elixir/Mix unavailable; tests and precommit not run. Owner should run umbrella and client tests and verify Earth docking, desk proximity, reconnect and launch. Search for further Earth-undockable assumptions in the full checkout if regression failures occur.

## 2026-12-03 — Orbital forward-base taxi design (quest_engine)

- Owner approved passenger taxis from dockable forward mining bases to eligible planetary surfaces while retaining fatal personal-ship planetary collisions. [PLANETARY_TRANSIT.md](docs/story/PLANETARY_TRANSIT.md) revision 0.1 records the current source contracts and proposed round-trip, route capability, durable pilot-location, restart and security requirements.
- Mercury is the first proposed vertical slice; other planetary berths/routes stay closed until reviewed. A free development taxi transports only the pilot, leaves the ship/cargo at its existing orbital berth, and never changes the lethal exclusion sphere or docking/launch geometry. No gas/ice giant surface routes.
- Next proposed transit implementation: T1 pure capability and route validation after the existing quest-engine regression gate. T2–T4 add durable transfer authority, reusable character region and complete return trip. Design only; no runtime changes, tests, migrations, manual verification or deployment. Mix executable unavailable in editing environment.

## 2026-12-03 — Research, technology and planetary development design (quest_engine)

- Owner approved formalizing the research direction; [Research and technology](docs/story/RESEARCH_AND_TECHNOLOGY.md) revision 0.1 defines evidence-driven research, a validated technology dependency graph, facilities, blueprint entitlements, planetary capability restrictions and eventual persistent construction.
- Proposed first research vertical slice: an optional thermal protection project based on Mercury-related observations and laboratory validation, without requiring surface gameplay. Exact resource quantities, licenses, facility content and first landing region remain open.
- Preserve the existing campaign and player progress. Research is not a route unlock or replacement for the Mercury Ledger. Reusable on-foot movement and entity-driven scripting remain foundational engine work; complete the current quest regression gate before approving additional runtime milestones.
- Documentation only; no runtime changes, migrations, test additions, gameplay verification or deployment. Future test gates are specified in the design document. `mix precommit` cannot be run without the Elixir/Mix toolchain in the editing environment.

## 2026-12-02 — External quest-engine review corrections (quest_engine only)

- Baseline owner verification before this review: Core 377, SpaceNova 165, SpaceNovaWeb 121, JavaScript 627; all 1,290 passed, with completed Account Holder HUD, both checks, 300-credit receipt, updated Juno greeting and footer shown in the desktop client.
- Compatible forward content revisions restore saved progress to the current revision after checking objective IDs, evidence, dependencies, fee funding, scope shape and minimum consumed-event history. Persist the new revision only on a successful mutation under the existing locks. Completed rows and payout receipts are not rewritten merely by reading them. Downgrades/incompatible saved facts fail closed with a named warning; there is no automatic reset. This is a saved-fact compatibility strategy, not archival of old definitions: unrecorded objective semantics and changed future rewards cannot be inferred from a legacy row. Review incompatible changes explicitly before deployment; do not use revision bumps to change settled evidence or fee amounts.
- Added structured feature-gated debug diagnostics for rejected transitions, routing, dialogue and prerequisite failures, and warnings for decode failures, missing receipts and rolled-back settlement. Disabled invalid catalog content logs an error without aborting application startup. Enabled invalid content still fails startup.
- Moved mission HUD prompts, chapter title and contact labels into validated presentation data; readiness derives from the actual objective set. Eligibility consumes the legacy Story.public completion fact instead of a numeric terminal step; Persistence owns eligibility/receipt DB reads and retains the prologue-first lock order and receipt invariant.
- Catalog discovers every campaign/**/*.exs, validates roster and Router, rejects duplicate mission IDs/revisions and ambiguous cross-mission topic IDs, and publishes the immutable snapshot through persistent_term (owned by the supervised process). Channel routes known topics, not a hardcoded chapter prefix; existing following_money topics remain compatible, new content uses quest.*. No arbitrary client event or content execution. HUD chooses active, then available, then completed, with stable mission ID as a deterministic tie-break; explicit dependencies between scripted missions remain future work. Station returns the selected HUD projection from its already-loaded/committed state, avoiding a redundant load of that mission in the channel. Other eligible missions still require reads; this is not a bulk query optimization or a dynamic reload implementation.
- Named unknown literal keys and non-existent parser atoms without atom creation; simplified expiry diagnostics without altering authorization. An abandoned/unfinished mission with an advance incurs no debit until turn-in. There is no abandonment/reset API today and mission identity is once-only, so it cannot be farmed by resetting; design explicit settlement/forfeiture before adding abandonment.
- Nine additional quest tests authored (61 expected, formerly 52), covering revisions, processed history, content validation, generic presentation, completion facts, catalog discovery/disabled isolation and literal keys; existing station tests extended. No new database migrations, production activation or second mission. Editing environment attempt to run mix test failed with exit 127: mix: command not found. No compilation, regression, precommit or new gameplay pass claimed. Run mix test apps/spacenova/test/spacenova/quest, mix test, mix precommit and verify the existing completed pilot in dev. Independent DB concurrency and account writer lock audit still outstanding.

## 2026-12-02 — Account Holder manual verification and HUD/dialogue corrections (quest_engine)

- Owner playtested the direct-payment path in the actual desktop game: Juno offer and acceptance, Tarek commercial records, Sera fee preview and explicit payment, 1,700 -> 1,660 -> 1,960 credits (net +260), and 1,960 after reboot. Juno no longer offered the completed assignment after reconnect. Existing station services remained accessible. A first acceptance failed after approximately two minutes; immediate fresh offer/acceptance succeeded. Expiry is consistent with the original 60-second window, not independently proven by logs. Observed stale Leaked Routes HUD, old Juno greeting and misleading read-only dialogue footer.
- Owner approved the fixes. Added Quest.Presentation for the reviewed M1 HUD and Juno greeting, projected from persisted mission state and actual reward receipt. World join snapshot and post-commit private channel story_updated push use the projection, preserving legacy internal progress and one-shot radio scenes. The HUD marks the assignment (not all of Chapter 2) complete, has two objective checks, shows no skip/action controls, and uses the actual credited reward. New chapter label comes from server title. This is a first-mission presentation adapter, not generic multi-mission sequencing.
- Extended server confirmation lifetime to 300 seconds; exact session/pilot/mission/revision/contact checks and context invalidation remain. Distinguishes missing/expired offer and fee preview, without authorizing stale context. Client replaces stale buttons with Reopen conversation; updated shared HEEx dialogue footer and client handling. Native Tauri stages this same template and JS, so rebuild/relaunch the development client.
- Added one new SQL sandbox station/HUD test (52 quest tests expected) and one JS HUD test; expanded context expiry tests. New tests not compiled or executed in editing environment. 3B2 automated suite counts not independently supplied; direct-payment live path verified by owner screenshots/reports, not advance live path or deliberate concurrent duplicate settlement. No migration, production enablement, next mission, or deployment. Recheck the completed pilot HUD and Juno greeting after rebuild, then verify active HUD and expiration recovery on another eligible pilot.

## 2026-12-02 — Quest engine 3B1 verification and 3B2 development station integration

- Owner reports everything passes after the 3B1 quest suite (44 expected) and umbrella regression instructions. Exact counts and precommit output not supplied.
- Added supervised Quest.Catalog: loads the reviewed mission and NPC registry once at application startup, validates all authored contacts against Core's actual roster, builds immutable routing snapshot, fails startup on invalid content.
- Added Quest.Station: obtains authenticated session and fresh authoritative Core greeting; projects eligible authored dialogue, binds offer/fee preview to session, pilot, revision and exact contact for 60 seconds, generates server event IDs, and returns successful fee/reward messages only after transactional settlement. Existing channel consumes context before each dialogue; walking, closing, launch and dock clear it. A completed record is read-only. Closing or returning to greeting declines an offer/preview.
- Wired ordinary World dialogue projection and authenticated WorldChannel following_money topics. Opt-in only for development startup with SPACENOVA_SCRIPTED_QUESTS=1; production is disabled by runtime configuration. Existing story routing and NPC services remain intact. Registry starts even when the feature is off.
- Seven new quest adapter tests exercise the reviewed definition, real Core roster replies and database settlement, both funding paths, context mismatch/expiry and wrong contact. One channel test rejects forged interactions from open space. Expected quest suite 51 tests plus one new channel test. New tests and compilation not executed here; no migration added or deployment made.
- Deliberate integration decisions: a server-verified greeting is a point-in-time interaction fact, not a map lock held during database settlement. No database work runs inside the physics process. The client-facing response includes quest status and dialogue receipt text; the main story HUD/journal and positive end-to-end channel playthrough are not yet verified or integrated. Independent-connection concurrency and full account writer lock-order audit remain outstanding. Do not enable production until these gates and manual verification pass.

## 2026-12-02 — Quest engine 3A verification and 3B1 station dialogue groundwork

- Owner reports everything passes after the requested milestone 3A migration/quest suite (38 expected) and umbrella regression run. Exact suite counts, migration output and precommit were not provided.
- Inspected World.station_talk, WorldChannel's station_story_offer context and Core MapServer's parked-ship/room/range validation. Successful Core.StationAttendants dialogue now carries the canonical station_id along with attendant_id; no client-provided station is trusted. Added one Core regression test across both station rosters.
- Added pure Quest.Dialogue projection and resolver: chapter eligibility, pinned mission/revision, pilot and scope isolation, exact station/NPC/name binding, offer and fee-preview context, parallel/ordered objective visibility, read-only completed evidence reviews and turn-in gating. Reuses Engine.eligible?/2. Six new tests use the authored mission and real Core roster.
- Expected quest suite 44 tests plus one new Core test. Not compiled or executed in editing environment. No World/Channel mutation route, session-context management, HUD updates or live quest activation yet. Next: verify tests, audit locking/concurrency and bind the conversation context to authenticated session and exact station contact; settle and publish only committed changes.
- No migrations or new quest gameplay in this step. Existing legacy story routing remains unchanged; successful station dialogue payload now has an additive station_id field.

## 2026-12-02 — Quest engine milestone 3A (quest_engine only)

- Populated the owner-generated migration 20261203022850_create_quest_instances.exs; personal instance identity is unique by pilot/mission, revision pinned, active/completed status and scope constrained, account deletion cascades to owned instances.
- Added Quest.Instance, Codec and Persistence: explicit JSON encoding and strict consistency checks, server-owned router index, prologue/prior/account/instance locking, authoritative prerequisite and balance reads, atomic state/debit/advance/reward settlement with existing Story.Reward receipts. An inconsistent receipt fails closed.
- Ten SQL sandbox tests added for restoration, eligibility, fees (0/39/40/500 credits), duplicate payouts, pilot isolation, corrupt state and enclosing transaction rollback. Expected quest suite 38 tests; not compiled, migrated or run in editing environment. Independent-connection concurrency tests and other writer lock-order audit remain pending.
- No legacy gameplay changes, live station integration, public event endpoint, production deployment or manual verification. Back up the local generated blank migration before pulling the committed populated version. Next: local migration and regression tests, then trusted station integration.

## 2026-12-02 — Quest engine 2B verification and 3A persistence design

- Owner reports everything passes following the requested quest test suite (28 expected) and full umbrella regression run. Exact umbrella count and precommit status not supplied; no independent execution claimed.
- Inspected existing Story progress/reward settlement, PlayerAccount and pure engine. Added docs/story/QUEST_PERSISTENCE.md: proposed personal mission instance table with stable pilot/mission identity, revision pinning and JSON state; reuse existing unique story reward receipts; preserve legacy prologue-first lock order, recheck authoritative facts under lock and commit state/credits/receipts together.
- Next: migration generation with Mix, state codec/schema, transactional adapter and DB tests, then verified station integration. No gameplay code, migration, live data or deployment changed in this design step. Specific storage design pending review.

## 2026-12-02 — Quest engine milestone 2B (quest_engine only)

- Added pure SpaceNova.Quest.Engine, Event, State, Effect and Router modules. Router validates definitions and indexes targeted event bindings; personal state pins revision, scope and owner. Explicit acceptance requires completed unskipped prior chapter, flags and receipts. Parallel/ordered objectives, exact contact matching, read-only previews, event/objective replay rejection and once-only transition to completed.
- Fee and reward intents implement the approved Account Holder economics: full 40-credit debit or advance, 300 gross, 40 advance offset only when needed. Effects are proposals, not executed transactions. Server adapters must provide verified events and locked facts, then atomically persist state/effects.
- Twelve pure ExUnit tests added using the authored mission; expected quest suite 28 tests including the sixteen owner-reported passing tests. Not compiled or run here (Elixir/Mix unavailable); umbrella regression and precommit also pending. No gameplay/manual verification or deployment.
- Decisions: explicit internal event envelope, once-only state identity excludes revision, system scope derived from chapter with optional station/global scope; only personal ownership and targeted interactions implemented. Global quest execution, durable deduplication, chapter sequencing, roster validation and world effects remain future work.
- No changes to existing gameplay, database schemas, or follow_the_copy. Next: local test gate, then trusted station adapter and transactional persistence/reward settlement for The Account Holder.

## 2026-12-02 — Global quests and dynamic world events (quest_engine only)

- Owner reports all sixteen quest engine tests pass after milestone 2A.
- Owner approved scope-aware and ownership-aware global quests and the ability for quests to trigger world events such as solar flares and pirate raids.
- Added docs/story/WORLD_EVENTS.md and linked it from QUEST_ENGINE.md. Separate trusted facts from persistent world-event instances; define bidirectional quest/event flows, effect requests, lifecycle/recovery, idempotency, event chains and scope/fairness boundaries. Specific mechanics and balance remain proposals.
- This is architecture approval, not immediate activation of shared quests or environmental hazards. The Account Holder remains the first playable target. No code, migrations, tests or deployment in this documentation change; no manual verification.

## 2026-12-02 — Quest engine milestone 2A (quest_engine only)

- Owner reports all eight foundation tests and full umbrella suite passed after the loader test sigil delimiter fix (0560dbb); full-suite counts were not supplied.
- Added single-mission Campaign validation, a separately loaded campaign content directory, and the Account Holder definition plus individual Juno, Tarek and Sera NPC scripts. Validates referenced topics, separate offer/acceptance and preview/confirmation, unique IDs/evidence, known acyclic dependencies and the bounded fee/advance contract.
- Eight campaign tests added. No live gameplay wiring, economic effect, database migration or legacy story modification. The mission is not playable. Content revision 1 and newly assigned acceptance/confirmation topic IDs are implementation decisions; approved narrative revision 0.3 remains unchanged.
- New tests, full suite and precommit not run in editing environment (no Elixir/Mix); no manual verification or deployment. Next: run both quest suites locally, then implement pure transitions and campaign sequencing (2B) before trusted event and persistence integration.

## 2026-12-02 — Quest engine milestone 1 (quest_engine branch only)

- Owner approved separate per-character Elixir .exs scripts and campaign definitions, with a compiled server-authoritative engine inspired by EQEmulator. Architecture and phased rollout: docs/story/QUEST_ENGINE.md.
- Added isolated SpaceNova.Quest.Loader, Definition and Registry modules: literal-only parsing without evaluating code, strict initial read-only NPC schema, station/contact identity and duplicate rejection, complete candidate snapshot or error. No runtime wiring, quest acceptance, progression, economy, migration or live reload yet.
- Added an Orin Dask sample script using his existing refinery answer. The live roster and all four baseline topics remain unchanged.
- Eight pure ExUnit tests added for lookup, station isolation, duplicate and invalid definitions, rejecting execution, and candidate failure. Tests and mix precommit NOT run: Elixir/Mix unavailable in the editing environment. Manual verification not performed; no deployment.
- Next: locally run the new tests and regression suite, then define campaign objectives and trusted event bindings for The Account Holder. Preserve First Run and Leaked Routes unchanged. No changes to follow_the_copy.

## 2026-12-01 — Chapter 2 design revision 0.2

Owner decisions on the Following the Money draft, applied to `docs/story/01-sol/02-following-the-money.md` and the campaign bible.

- **Escape-as-victory withdrawn from Chapter 2 and placed at Chapter 4.** Offering an escape route against a winnable opponent teaches a player to disengage from every encounter and spends a strong device on a routine raider. Cinder-04 reverts to Chapter 1's victory-or-surrender outcomes. The campaign's single unwinnable encounter is now specified in `CAMPAIGN.md` under "The unwinnable encounter (proposed)" and placed in Chapter 04, Beyond the Frontier: by then the pilot has beaten raiders for three chapters and expects a hostile contact to be a solvable problem, and the outer-system experiment site is where the first thing far beyond a SpaceNova should appear. Requirements recorded: signposted as out of class before the first shot, withdrawal stated as the objective rather than deduced, impossible by construction rather than by an inflated health pool, survivable on death, used exactly once, and naming nobody. The "survived and withdrew" settlement is built there, once, for the encounter designed around it.
- **Sera's depot charge is now a live fee, not backstory.** The historical eleven-month-old payment is replaced by an access-processing fee the pilot pays at her desk to have the depot record released — 40 credits, the same mechanism and clearing house under investigation, billed under the same reference family. It is gated to this chapter onward so no pilot is charged before the story explains the charge, and it can never soft-lock: a pilot who cannot cover it has Juno's budget advance the amount, itemized against the Mission 1 reward, with no blocked objective and no negative balance. Chapter net payout is 1,460. This is now a named implementation dependency, since no existing station service deducts credits as part of a story objective.
- **Orin Dask's name is accepted** and recorded as settled in `CHARACTERS.md`. His implemented operations dialogue stands regardless of the chapter; only the witness role is still pending approval with Chapter 2.
- Verification and recovery sections updated to match: the fee is charged exactly once and never on a repeat read, a zero-balance pilot is explicitly tested, fleeing without settling does not complete the transit, and repeated combat failure must be survivable rather than merely theoretically recoverable.
- Still design only. No code, no tests, nothing implemented, no approval recorded beyond the three decisions above.

## 2026-12-01 — Chapter 2 design: Following the Money

- Wrote `docs/story/01-sol/02-following-the-money.md`, the complete chapter design for SOL Chapter 02, following the twelve-section template in `MISSION_DESIGN.md`. Design only: no code, no tests, no gameplay change, and nothing is implemented. It is linked from `CAMPAIGN.md`, the phase README and Chapter 1, each of which now records it as design complete and awaiting approval.
- Three missions, 300 / 500 / 700 credits, total 1,500: commercial investigation with Tarek Sol and Sera Vale at Green Starbase; a two-leg assignment confirming at Venus with Nadia Pell and then obtaining the refinery's own access-processing log from Orin Dask at the Mercurial Forward Base; and a protected return leg carrying that log through a scoped intercept, Cinder-04, to a debrief with Juno Rook.
- The chapter makes the Mercurial Forward Base a required campaign destination rather than scenery, and promotes Orin Dask from flavour post to the chapter's witness. He never leaves his post and never names a suspect; he produces his own billing records against his employer's interest.
- Narrative payoff: the VX-204 charge bought a standing subscription to handling schedules across several operators, not a one-off route copy, and one purchase names an onward Jovian handling contractor absent from any manifest. That is the chain of compromised contracts the revelation ladder expects from SOL, and the lead into Chapter 3's Supply Line. The Directorate, the Resonance Array, the Architects and the SOL leaker remain unnamed, and all three Chapter 1 suspects remain plausible; the Green Starbase depot deliberately appears in the same billing family for an ordinary consignment, which clears nobody and implicates nobody.
- Evasion is proposed as a first-class success condition for the intercept, alongside victory and accepted surrender, so a pilot who prefers flying and trading to fighting can finish the chapter. `CAMPAIGN.md` asks for that explicitly and no existing encounter offers it.
- Section 10 names four implementation dependencies that do not exist today: story objectives keyed to a verified berth (`docked_station_id` exists but no objective consumes it); station-scoped story topics, since `Story.topics/2` is still keyed by bare contact id while rosters and character models are now station-scoped; the evasion success path and its cleanup rules; and confirmation that chapter selection generalizes beyond two chapters.
- Proposed steps fit the existing 1–10 `story_progress_step_range` constraint, so no migration is implied. Chapter 1's step 8 intercept and Chapter 2's step 8 intercept are different encounters with different origins and different valid outcomes, which section 8 calls out as a selection hazard.
- Not performed: no approval, no implementation, no tests written or run for this chapter. Section 12 lists the decisions needing review, including whether to rename Orin Dask before he accumulates campaign dependencies.

## 2026-12-01 — Closing dialogue at the forward base

- Orin Dask gains one pilot-specific topic, "Ask about access-processing charges", offered only to a pilot whose Leaked Routes case is closed (step 10) and who actually holds the `clearing_audit` flag, so the evidence is never referenced before the objective that produces it. It uses the existing story-topic seam (`SpaceNova.Story.topics/2` appended through `with_story_topics/2`); no new dialogue mechanism was added.
- The reply is read-only and records nothing. Operations explains what an access-processing charge is from the industry side — a clearing house's fee for opening a record to somebody outside the original distribution, always logged, with the account behind it not necessarily so — names no suspect, does not utter the VX-204 reference itself, and says the question belongs to an investigator rather than a refinery. Juno Rook remains the issuer of whatever comes next.
- This is deliberately not Chapter 2. `docs/story/01-sol/01-leaked-routes.md` states "Do not offer a playable Chapter 2 until its design and implementation are approved", and no `docs/story/02-*` design exists. Nothing here issues an assignment, grants evidence, moves credits or changes a step, and `Chapter.topics/2` for `missions` at step 10 remains empty.
- Fixed a latent crash while adding it: `LeakedRoutes.offer_topics/1` had clauses only for the two offer topics, so any read-only topic routed through it would have raised. It now returns nil for every other topic.
- Added three regressions: the topic and its reply at a closed case; the topic being absent at every earlier step, without the audit flag, and when the chapter is skipped; and the topic belonging to `operations` alone while Juno still holds the next assignment. Not run: `apps/spacenova` cannot be compiled in this environment, so these are parse-checked only and need `cd apps/spacenova && mix test` locally.
- Known limitation: story topics are keyed by bare contact id, so a future station that also named a post `operations` would inherit this topic. Station-scoped story topics are the same fix already applied to rosters and character models, and are not done here.

## 2026-12-01 — Forward base arrival guidance

- The docked panel still told every pilot to "walk to the small illuminated door at the back of the hangar to enter the station", which is Green Starbase guidance: at a forward base that door opens onto reused concourse geometry whose service rooms are unstaffed. Spotted in a cockpit screenshot of the Mercury berth, not by a test.
- Arrival guidance is now chosen by station. Green Starbase keeps its wording; a named forward base points the pilot at the hangar and the `E` prompt instead; a station the client cannot name promises nothing beyond the berth being secure.
- `node --test js/game/*_test.mjs`: 626 pass, 0 fail (1 added). `apps/core` unchanged at 376. Not performed: a repeat cockpit check of the corrected panel.

## 2026-12-01 — Mercury's first station post

- Attendant rosters in `Core.World.StationAttendants` are keyed by canonical station identifier instead of being one flat list. A contact id is local to its station, which is what `docs/story/CHARACTERS.md` already specified: a pilot can only reach the roster of the station they are berthed at, so the six Green Starbase posts are unreachable from Mercury and vice versa. The blanket refusal that previously stood in for this is gone; kiosk transactions, refits and the scripted hull patch are still restricted to the station holding service authority.
- Added one post at the Mercurial Forward Base: Orin Dask, Operations Supervisor, in the arrival hangar at -14, 30. Four topics — what the base is, how the berth works, what the refinery produces, what services exist. Dialogue only: he issues no contracts, sells nothing and cannot move credits or ship condition, so the forward base still has no service authority of any kind. He is placed outside conversation range of the berth, so a pilot walks to him rather than being spoken at on arrival.
- The character is proposed, not approved story design, and is recorded as such in `CHARACTERS.md`. The role follows Mercury's documented faction emphasis (energy-intensive industry, tight technical standards, dependence on imported consumables) and his refinery answer uses the station's real stock profile from `Core.Universe.SpaceBases`, rare ores and refined minerals, rather than invented output. No settlement history or personal background is asserted. The berth topic doubles as a diegetic explanation of the five-second hold and the impact rule.
- He renders as the procedural figure, as Eno Kade does. Character-model lookup is now keyed by station plus contact key rather than by contact key alone: a flat id lookup would have dressed a future station's staff in Green Starbase's models, which `CHARACTERS.md` warns against, and `missions` at another station would have loaded Juno Rook.
- The docked panel at a forward base now points the pilot at the operations post instead of claiming no crew is present.
- `apps/core`: 376 tests, 0 failures (2 added, covering the post being reachable only on foot and in range, every scripted topic answering, invented topics being refused, no service authority at the post, and each station's roster holding only its own). `node --test js/game/*_test.mjs`: 625 pass, 0 fail (2 added, covering station-scoped model resolution and the procedural fallback). Existing green roster regressions were rescoped to name their station explicitly and still pass unchanged.
- Not performed: any cockpit verification of this NPC. Walking to Orin, the `E` prompt, the four topics and his procedural figure have not been seen in the native client, and no SBS headset view was checked. No release or deployment.

## 2026-12-01 — Forward base interior was never entered

- Cockpit playtest: docking at Mercury succeeded, but the pilot stayed in the cockpit instead of entering the station. The server was correct throughout — the berth, the pose, the roster and the identity were all right. The interior is drawn client-side, and both of its visibility gates tested the *map name* against `^sol:free_<id>$`, the private deep-space region the Green Starbase lives in. A shared planetary region can never match that, so the interior was never shown and the SBS headset view was gated the same way.
- Both gates now key on the berth's station, which the server already reports, rather than on the shape of the map identifier: `stationInteriorVisible/1` (desktop viewport) and `pilotBerthedInWorld/2` (headset) replace `greenStarbaseInteriorVisible/1` and `pilotDockedInWorld/2`. Neither carries a list of dockable stations of its own; a berth with a server-reported station is enough. Snapshots predating station identity report none and can only be Green Starbase, so the free-flight region stays an accepted fallback and Green Starbase behaviour is unchanged.
- The headset client now tracks the berth's station and the docking hold's station, and the SBS countdown names the station it is counting down for instead of reading `GREEN STARBASE` at Mercury. Long names drop to a smaller face so they fit the canvas.
- The renamed predicates are the whole fix; the interior geometry, walking controls, camera anchoring and attendant roster are untouched. Mercury still has no crew.
- `node --test js/game/*_test.mjs`: 623 pass, 0 fail (2 added, covering a forward-base berth entering the interior, a berth whose station the server did not report, and another pilot's berth never entering on their behalf). `apps/core`: 374 tests, 0 failures. Three source-text assertions in `helmet_gaze_integration_test.mjs` were updated to pin the new call signatures.
- Not performed: a repeat cockpit playtest. Docking, the interior, the walk, launch and a docked reconnect at Mercury all still need confirming in the native client, and the SBS headset view has not been looked at.

## 2026-12-01 — Mercurial Forward Base docking

- Generalized the Green Starbase docking architecture around canonical station identity (`Core.Universe.Stations`): `sol:starbase:green` and `sol:base:<body>`, with Mercury the only forward base whose berths are open. One map owns at most one station, a berth records the station it belongs to on the entity and in the durable pose, and existing Green Starbase save records without an identifier still restore as Green Starbase.
- Mercury reuses MapServer's existing five-second server-authoritative hold unchanged. `Core.World.ForwardBaseDocking` adds only a 120 km berth envelope outside the station's existing 600 km collision hull; the hull test still runs first, so a high-speed arrival takes its swept-hull impact and damage and can only begin the hold once that impact has stopped it. The forward base collision system is not disabled anywhere, and no other planetary base became dockable.
- A berth normalizes the parked pose to 20 km of hull clearance on the bearing the pilot arrived from, so the saved pose revalidates on reconnection instead of resting on the collision boundary. Launch releases radially outward from the planet through the station at 800 km of clearance, facing away: clear of the hull, clear of the berth envelope so an idle pilot is not instantly re-docked, and clear of the planet's exclusion sphere on every registered body.
- The interior reuses Green Starbase geometry and walking controls with Mercurial Forward Base identity, and inherits none of its services: attendants, dialogue, kiosk purchases, refits and the prologue hull-patch bench are refused at a forward base. Station interior presence is now scoped by station identifier rather than by private flight map, so Mercury pilots see each other and Green Starbase pilots never appear inside Mercury.
- Campaign docking objectives are gated to Green Starbase, both on the live dock event and on the offline-dock reconciliation at join, so a Mercury berth cannot satisfy them. No story content, receipt or progress row was changed; VX-204, Cassian Voss and Chapter 2 remain unimplemented.
- Added 42 Elixir regressions (station identity, berth envelope and eligibility, the five-second hold, cancellation on throttle and on departure, high-speed impact damage before docking, interior entry without services, launch geometry, reconnect and wrong-station rejection, multiplayer station isolation, other bases staying non-dockable) and 7 JS regressions. `apps/core`: 374 tests, 0 failures. `node --test js/game/*_test.mjs`: 621 pass, 0 fail.
- Umbrella `mix test` on this branch: `apps/core` 374, `apps/spacenova` 110, `apps/spacenova_web` 120, 0 failures, with all three apps compiling cleanly and no new warnings. This was the first compile of `pilot_location.ex`, `spacenova/world.ex`, `station_pilots.ex` and `world_channel.ex`, which the editing environment cannot build (hex.pm unreachable, so `mix deps.get` fails there; `apps/core` has no external dependencies and does run). An earlier local run reporting the same 110 and 120 was on a checkout without this milestone — `apps/core` read 332 there, its pre-change count — and those totals are identical either way, since this milestone adds no Elixir test to either app.
- Scope of that result: those two suites prove compilation and no regression in berth persistence, the reconnect path, station-scoped presence and the story gating. They contain no test that targets the new station-identity behaviour itself; the Mercury-specific coverage all lives in `apps/core`, so the forward-base branches of `StationPilots` and of the campaign gating are exercised by review and by their `apps/core` counterparts rather than directly.
- Not run as a unit: `mix precommit`. Its `format --check-formatted` step cannot pass repo-wide, because under the CI-pinned Elixir 1.18.4, 84 of 113 `apps/core` files were already unformatted before this change. The five new files are formatted; no pre-existing file was reformatted, so that gate is unchanged rather than fixed, and it needs a separate pass.
- Not performed: any manual verification. No in-cockpit Mercury approach, dock, walk, launch or reconnect; no two-pilot interior check; no SBS headset view; no Green Starbase playthrough re-run. No release or deployment.

## 2026-11-28 — SBS token comparison maintenance

- Replaced the deprecated ring comparison API in both invitation and session token verification with subtle::ConstantTimeEq; retained ring secure randomness and the existing token lifetime, single-use and TLS checks. Promoted the already locked subtle 2.6.1 to a direct dependency, without updating other Cargo packages.
- Added token comparison regression coverage (matching, mismatched, truncated and extended tokens). Cargo/Mix unavailable in editing environment; locked build, Rust tests, Mix precommit and manual SBS pairing remain pending. No release or deployment.

## 2026-11-27 — Docked repair HUD synchronization

- Local native playtest reported stale upper-left hull after complimentary repair. The server already returns its repaired parked condition; the native client now renders those confirmed values independently of the dialogue lifecycle. Join includes the authenticated ship's private condition, including docked reconnects; fitting reuses the same HUD presenter. Stale flight entities cannot overwrite docked health. No gameplay economy or repair authorization changes.
- Added JS regression coverage for damaged/repaired values, shield capacity, absent telemetry, repair callback ordering and reconnect wiring. Manual native repair/restart/launch and Elixir suite pending. No production deployment.

## 2026-11-27 — Leaked Routes: Secure the Record implementation candidate

- Extended existing chapter through step 10: Nadia's explicit local Venus offer, private Breaker-09 on a verified Venus-origin Earth-bound cruise (12% or later), attempt identity bound to pilot and voyage, map-verified surrender/victory, failure/retry and Juno's final 600-credit receipt. Records remain non-cargo. No new faction or system unlock; Chapter 2 remains design-only. Reuses existing tactical settlement and native UI, disables Breaker cargo seizure.
- Follow the Copy was manually played through stage 7 in the native client, with Earth/Venus communications, reconnect state, location and 1,100-credit inventory observed. Earlier local tests reported passing; latest native-only and M3 changes still require full Mix/Node/precommit and stock-ship playthrough. Wrong-planet and duplicate payout manual verification remain pending. Recovery uses runtime settlement receipt when present; if unavailable, retry a new voyage, never infer victory. No release/deployment.

## 2026-11-27 — Native-only gameplay entry

- Retired the hosted /play cockpit for authenticated and anonymous visitors; legacy links redirect to the landing page with a desktop-client notice. Browser login now returns to account/home services; landing offers the official GitHub release download. Retained registration, verification, recovery, equipment management, SBS /helmet and native JSON/socket APIs. Kept the shared HEEx cockpit template and renderer because the Tauri staging pipeline consumes them locally.
- Updated controller regressions for retired gameplay, account sessions and download links. Native markup tests retain cockpit coverage. This is product-surface retirement, not native-client attestation or an API access-control change. Existing native clients and production v0.3.9 are unchanged; local Mix/Node and manual native/SBS verification pending.

## 2026-11-27 — Leaked Routes: Follow the Copy implementation candidate

- Extends steps 4–7, exact Juno offer, Earth dispatch and Venus audit contacts, durable evidence and 400-credit receipt; validates session, voyage, destination, live entity and tactical state; reuses the shared dispatcher UI. M3 disabled; no migration, new cargo, faction or roster changes.
- Added pure transition, contact predicate, reward persistence and HUD tests. M1 production playthrough confirmed +200 credits and reconnect persistence. Elixir/Mix unavailable in editing environment; no automated execution claimed. Concurrent reward, channel integration, native/SBS and manual M2 playthrough remain pending. M2 pause not enabled. No release/deployment.

## 2026-11-27 — Leaked Routes: Distribution List implementation

- Added a chapter-specific pure transition module and additive progress row on authenticated acceptance, preserving the original prologue row and receipt. M1 uses existing Juno/Eno/Tarek positions, channel-bound offer/accept, two verified records in either order and transactional 200-credit receipt; HUD and radio identify Leaked Routes. Stops at step 4, incomplete, awaiting Follow the Copy. M2/M3, remote contacts and Breaker-09 are not enabled. No schema migration or new roster. Added regression tests; Mix/JS execution and manual playthrough pending (no Elixir runtime in editing environment).

## 2026-11-26 — Leaked Routes chapter design (design only)

- Drafted `docs/story/01-sol/01-leaked-routes.md` revision 0.1: three separately accepted main-campaign missions, local Green Starbase investigation, Earth dispatch and proposed Venus auditor Nadia Pell, private Breaker-09 return intercept, authored evidence provenance, full dialogue/HUD, proposed 200/400/600 credit receipts, ten-step compatibility mapping and recovery/test/playthrough plan. Culprit unresolved; lead is a clearing account for Following the Money. Cross-checked current station topics, dispatcher, private traffic, tactical outcomes, progress and reward code; local remote contacts, chapter dispatch and new encounter remain implementation dependencies. No gameplay, schema, roster or travel changes. Owner review required before implementation; no runtime tests executed.

## 2026-11-26 — Main-campaign mission design contract (design only)

- Added `docs/story/MISSION_DESIGN.md` revision 0.1: story-first scope, NPC acceptance, verified event and evidence contracts, per-pilot progression, transactional rewards, failure recovery, compatibility, chapter template and verification gates. Cross-checked current Prologue/Story modules and migration: prologue-specific dispatch, progress step range 1–10 and unique progress/reward receipts. Deferred optional, repeatable, epic equipment, faction and cooperative quests; no generic quest engine or runtime implementation. Linked story bible and updated agent guidance. Next: review and write Leaked Routes. Documentation only; no runtime tests run.

## 2026-11-26 — Approved historical timeline (design only)

- Added `docs/story/TIMELINE.md` revision 0.1 following owner approval: First Crossing year 0, Frontier Century 1–100, Great Expansion 100–250, Prosperity 250–400, Growing Tensions 400–480, Fracture 480–500, First Run year 500. Retained the four overarching ages; left exact incidents, founding dates, calendar and the Architects' chronology open. Distinguished shared historical chronology from live simulation and personal campaign progress. Updated lore, campaign, faction/character references, story index and agent guidance. Next: MISSION_DESIGN.md. Documentation only; no gameplay or runtime tests.

## 2026-11-26 — Persistent character and quest design (documentation only)

- Added `docs/story/CHARACTERS.md` revision 0.1 recording the agreed limited-sandbox MMO rule: permanent stationary NPCs remain at their home and service location while per-pilot narrative options evolve. Recorded all six existing Green Starbase contacts (including Tarek Sol and Sera Vale), local keys, rooms, positions, existing model mappings, Earth-orbit Ross, and Vesper-02/Corsair-17 encounter scope. Aligned campaign and faction references, added agent guidance and proposed additive/versioned mission design. No new roster, runtime behavior, service changes or travel permissions; source roster and placement cross-checked, no runtime tests executed.

## 2026-11-26 — Faction design bible (design only)

- Created `docs/story/FACTIONS.md` revision 0.1: six existing commercial/civilian organization IDs, nine SOL territorial authorities, Green Starbase neutrality, proposed economic dependencies, Directorate ideology and internal currents, relationship tensions, coalition and mission design constraints. Preserved `Core.Factions` identity and standing/warrant policies and First Run continuity. New profiles and slogans are proposals, not approved registry or gameplay changes; leaker, Directorate founding and leadership remain open. Linked campaign/lore/index and updated agent guidance. Documentation only; source identity and standing policy cross-checked, no runtime tests executed.

## 2026-11-26 — Accepted lore foundations (design only)

- Added `docs/story/LORE.md` revision 0.1 following owner approval of the historical premise and 500 years since humanity's first successful interstellar transit to Alpha Centauri. Recorded four ages, technological limitations, the gradual ancient-engineering revelation, and the distinction between accepted canon, working interpretations and open decisions. Updated campaign index, agent guidance and campaign references. No gameplay, travel permissions or database changes; documentation-only, no runtime tests run.

## 2026-11-26 — Galactic campaign bible (design only)

- Created `docs/story/CAMPAIGN.md` revision 0.1, story index and SOL workspace. Proposed five acts, 29 ordered system campaigns, a revelation ladder, recurring cast continuity, six SOL chapters including the implemented First Run, and narrative-to-gameplay constraints. The Directorate, ancient-network explanation, future settlements and endings are draft lore pending review. Existing prologue, catalogue, live travel lock and game code unchanged. Next milestone: approve campaign premise, then write and review Leaked Routes before implementation. Documentation-only; catalogue order checked, no runtime tests executed.

## 2026-11-26 — Opt-in remembered login

- Browser: unchecked by default; signed 30-day HttpOnly SameSite=Lax cookie (Secure on HTTPS), restores verified existing session, removed on logout. Desktop: distinct 30-day native-purpose credential exchanged at /api/native/resume for existing 900-second game-socket token. No password or bearer stored in web storage. Native vault scoped to validated server origin (Linux Secret Service via secret-tool; Windows Credential Manager). If unavailable, manual login works and user is informed; no plaintext fallback. Session rotation on login, logout and password reset revokes remembered credentials; resume does not extend their expiry. Offline logout clears local vault where available but cannot guarantee server revocation. Existing single-session-per-account policy unchanged. Added browser/native API, transport, markup and vault wrapper regressions. Full Mix, Node, Cargo and Linux/Windows vault validation pending; requires updated server and native build.

## 2026-11-26 — Correct SOL wormhole bearing

- User corrected the mouth direction to east-southeast to align with the schematic Galactic Atlas. SOL mouth now (+84,000,000, +35,000,000, 0) game-km; radius and Pluto clearance unchanged. Updated placement and selection regressions. Paired mouth, transit lock and flight lab unchanged. Full runtime verification pending.

## 2026-11-26 — SOL frontier wormhole location

- Moved the SOL-side Alpha Centauri mouth to (-84,000,000, +35,000,000, 0) compressed game-km, radius 91 million, approximately 8.2 million beyond Pluto's orbital ring at west-southwest on the overhead Atlas (positive Y is down). The paired Alpha Centauri mouth is unchanged. Navigation publishes charted mouths with transit_available false. Both overhead and 3D Atlas display a distinct locked wormhole marker, selectable as its exact server-owned approach waypoint using existing SOL navigation; no jump or live portal interaction granted. Hidden in inner focus. Added placement and selection regressions. Full runtime validation pending; tunnel remains development-only.

## 2026-11-26 — Sharper wormhole turns

- Increased horizontal/vertical bend amplitude to 980/620 units and frequencies to 4π/7π, with five narrower choke points (minimum radius 230; entrance/exit remain 460). Existing 193-section geometry, steering authority, throttle, turbulence, exposure and ejection rules are unchanged. Renderer consumes the revised server geometry automatically. Strengthened geometry and unsteered-ejection regression; existing centerline steering regression retained. Independent numerical mirror: full-throttle unsteered ejection at 6.5 seconds; steered arrival at 40 seconds with 220/300 hull, minimum clearance about 68 units. Actual ExUnit and manual flight validation pending. Development lab only.

## 2026-11-26 — Wormhole visual and piloting refinement

- Replaced static wall colors with animated procedural plasma, flowing particle filaments, stronger cyan/gold 3D guidance rings, and a luminous exit ring instead of an opaque disc. Successful arrival reveals a procedural Alpha Centauri binary-star sky preview via a short fading transition; ejection/abort shows a SOL exterior preview. Neither changes actual pilot location. Increased centerline bends (740/480 units) and narrowed minimum radius from 350 to 270 units; geometry sampling doubled to 193 sections. Server still owns all geometry, collision, exposure and ejection; damage/cooldown constants unchanged. Added clearance telemetry and regressions for unsteered failure, steered success, mesh UV seam and arrival scene gating. Isolated lab only. Native/SBS and persistent transfer remain deferred; visual/GPU and full Mix/Node verification pending.

## 2026-11-26 — Wormhole boundary breach and ejection

- Removed the simulated tunnel wall clamp. Three continuous seconds outside the geometric radius triggers SOL entrance ejection, with ordinary accelerating hull exposure and 12 HP/s wall damage continuing through the recovery window. Steering back inside resets the countdown, never refunds damage. Zero hull wins over ejection or arrival. Voluntary abort also returns to the origin. Returned simulated ships stop taking exposure damage and have a server-owned ten-second re-entry cooldown; retry preserves current/max hull and shields while resetting the new transit timer. Lab shows boundary warnings, red viewport edge, countdown and re-entry controls, with a return-facing camera pose. Added core tests for breach/recovery/ejection/cooldown/retry/destruction/exit rejection. Still an isolated development lab: browser refresh explicitly resets the simulated ship; persisted disconnect recovery, live ship damage settlement and actual system transfer remain unimplemented. Full Mix/Node and visual validation pending.

## 2026-11-26 — SOL / Alpha Centauri wormhole flight lab

- Added an isolated development-only `/dev/wormhole` LiveView and a server-owned deterministic transit model. Existing FlightControls emits signed input; Three.js renders curved, narrowing sections, luminous filaments, guide rings and the exit from server-provided geometry. Lab steering is lateral pitch/yaw, not yet full ship attitude physics. Exposure bypasses shields: cumulative hull loss floor(t + 0.025*t²), t in seconds, plus 12 HP/s of wall contact. 9,600-unit tunnel at 240 units/s takes about 40 seconds at full thrust; zero hull destroys the simulated ship, abort retains simulated damage. Tests cover exposure, stationary destruction, forged input, wall contact, steering and abort. No pilot persistence, live warp authorization, destination map transfer, native cockpit or SBS integration; production routing remains disabled. Full Mix/Node and visual lab validation pending.

## 2026-11-26 — v0.3.8 release compiler gate

- Corrected consecutive `@doc` attributes in `SpaceNova.World` by moving the existing story-event documentation to `story_event/2`. No executable code changed. Release, communications and EC2 package jobs failed at `mix compile --warnings-as-errors` on 8f77b40; fresh CI validation pending. Keep the strict compiler gate and retry the existing v0.3.8 version, not a new patch bump.

## 2026-11-26 — Release regression alignment

- Updated the Atlas HUD markup regression to require only hull and shield in the movable floating ship-status panel, forbid the retired `hud-speed` element and client selector, and confirm the physical dashboard renders actual velocity. No runtime code or UI changes. Existing dashboard model tests cover velocity calculation. Full local release test rerun pending.

## 2026-11-26 — Sequential galactic campaign road

- All 29 systems now have a server-owned campaign phase; the first six retain the agreed SOL → Alpha Centauri → Barnard's Star → Sirius → Epsilon Eridani → Tau Ceti order. Later phases are provisional and arranged to reduce crossings on the existing schematic map. The SVG draws 28 directed, dashed planned connections behind interactive markers, labels phases, and shows previous/next systems. First leg gold means next campaign, not available travel. Replaced the provisional Alpha Centauri–Tau Ceti mouth pair with Alpha Centauri–Barnard's Star to match the chain; remaining physical mouths and unlock/transit logic are not implemented. Artwork and all marker positions unchanged. Added catalogue and renderer tests. Full Mix/precommit and native visual verification pending.

## 2026-11-26 — Galactic Atlas artwork

- Replaced schematic spiral strokes with a local, photographic-style galaxy art layer inside the interactive SVG. Guide rings, system marker coordinates, labels, selection and zoom remain independent of the image. The approved mockup's clean artwork derivative is supplied separately as `spacenova-galaxy-assets.zip`; extract at repository root and commit `apps/spacenova_web/priv/static/images/game/galaxy/milky-way.webp` before publishing a release. Existing native staging recursively copies game images. A missing asset displays a visible warning without disabling marker interaction. No live travel or catalogue changes. Focused renderer test added; native visual acceptance pending.

## 2026-11-26 — Galactic Atlas

- Added a three-scale Atlas (Galaxy, Star System, Local Space), procedural vector Milky Way art, 29 real named systems including SOL, selectable schematic markers, zoom/reset and read-only system inspection. Server sends catalogue once per world join, not on physics ticks. SOL's Orion Spur location is about 26,000 ly from the centre; neighbouring stars are spread for readability and their plotted positions are NOT astrometric. Alpha Centauri includes Proxima. Replaced unwired fictional expansion systems and links with Alpha Centauri and Tau Ceti; no expansion planets or live wormhole travel. Existing local waypoint and SOL travel commands unchanged. Sources: NASA https://science.nasa.gov/solar-system/solar-system-facts/ ; https://www.galaxies3d.org/stars-nearest-data.htm ; https://www.physics.unlv.edu/~jeffery/astro/star/star_table_nearest.html ; https://liveearthviewer.com/stars?focus=proxima-centauri . Test coverage added; full compile, precommit and native visual verification pending. First Run end-to-end user playtest reported complete.

## 2026-11-26 — Green Starbase safe arrival

- Reused cruise-to-station maps now reset the living undocked ship to a server-owned approach 2,000 local units from the hub, aligned with the open bay. An already embedded pose is recovered without additional damage; valid swept wall impacts retain damage and stopping behavior. Reject unsafe saved station poses while retaining valid docking checkpoints. Added pure, map transition and persistence regressions. No hull repair, quest reset, docking bypass or client change. Full compilation and live verification pending.

## 2026-11-26 — First Run orphaned rescue recovery

- Reconcile stage 6 at authenticated join and verified respawn only, using a fresh server navigation snapshot and checking for pending tactical cleanup. Missing tactical and pending encounters return to stage 5, preserve earlier flags and cargo, and rearm on a new voyage. Ordinary navigation broadcasts cannot reset a fight mid-settlement. No DB reset or new client command. Added pure and channel regression coverage; compilation and live retry pending. A lost surrender with no durable story result must be replayed, not granted automatically.

## 2026-11-26 — Cockpit pointer ownership

- Unified dashboard and mouse-capture pointer routing: unlocked physical dashboard clicks (including blank instrument surface) consume the event before steering capture, target selection or weapon handling. Escape or middle-click releases captured steering; clicking outside the dashboard resumes it. Pending native fallback requests are invalidated on release to prevent delayed recapture. Saved steering preference, throttle, keyboard flight and server authority unchanged. Added source-level routing regression coverage; packaged WebKit/desktop visual acceptance and full test suite pending.

## 2026-11-26 — Interstellar catalogue foundation

- Added `Core.Universe.StarSystems` and `Core.Universe.Wormholes`: unchanged SOL catalogue, two provisional expansion systems, reciprocal system-local wormhole mouths. Added focused tests and `docs/interstellar-navigation.md`. This is an unwired foundation; existing SOL campaign, NPC balance, saved voyages and live navigation unchanged. Compilation/tests pending.

## 2026-11-26 — Cockpit computer and tactical decisions

- Removed duplicate speed from the floating hull/shield window. Physical dashboard now shows velocity, throttle, context-sensitive target/range or objective and tactical/comms/Atlas/cargo controls. Desktop pointer clicks raycast the physical panel before mouse capture; existing authenticated tactical buttons/commands remain the fallback and share the same request state. Fixed Dart surrender eligibility (formerly Scow-only). Existing headset gaze surrender and flight status remain available; new dashboard tabs are desktop-interactive only in this pass. Own surrender, combat rebalance and full VR tab interaction are separate work. Regression tests added; installed-client and full Mix verification pending.

## 2026-11-26 — Encounter continuation wording

- After a successful hail, both encounter panels show "Resume course" instead of "Ignore / Resume course". Hail status is local to the displayed encounter and resets when it changes or closes; failed hails do not mark a new encounter as hailed. No navigation commands, encounter permissions, story logic or server payloads changed. Added focused label regression coverage and updated the First Run manual checklist. Automated execution and installed-client verification pending.

## 2026-11-26 — Shared SpaceNova account theme

- Login, registration, success, verification, resend and both password recovery views now use one `Layouts.auth` component, the existing SpaceNova title artwork, wordmark and palette. Preserve existing form IDs, routes, authentication, registration gates and token handling; browser title/description now match public branding. Internal SpaceNova namespaces, deployment, ship name and mail transport are unchanged. Added controller markup regression coverage; source reviewed, compilation, Mix precommit, controller tests and desktop/mobile visual checks pending.

## 2026-11-26 — Sparse deep-space debris for motion reference

- Increase only the client-side open-space field to a capped 0.22 fragments per 240-unit cell at the existing server intensity 0.025 (20% of peak Earth orbital debris density); shrink fragments to 1.5–7 scene units and reuse the orbital debris material. Keep deterministic map/cell coordinates and existing camera clearance. No speed lines, network payload changes, collision, mining, server physics, or changes to dense regions. Desktop and SBS share the existing instanced renderer; docked and cabin scenes remain separate. Eight focused Node generator tests passed in an isolated copy, including three new regression cases. Full JS suite, Mix precommit, installed-client build and manual desktop/SBS flight verification pending; density is a tuning starting point.

## 2026-11-25 — Shared Green Starbase pilot avatars

- Green Starbase remains one logical interior across private SOL flight maps. A docked authenticated world channel may query compact server-verified poses from active private-map sessions only; requests throttled to 350 ms, client poll 500 ms while docked. Reject undocked callers and ignore supplied IDs/positions. Names cached per channel while present. Render separate lightweight spacesuit avatars with nameplates, smoothed yaw/position, procedural walking, door opening for nearby remote pilots and disposal on departure. Desktop relay projection includes station pilot data for paired headset; direct helmet transport does not yet receive the shared roster. Initial implementation enumerates active sessions per docked viewer, no shared presence cache yet; no avatar collisions, customization or shared quests. Focused JS checks executed, added regression tests, full CI/precommit and manual two-pilot validation pending. No database migration.

## 2026-11-25 — Live player contacts on the SOL Atlas

- Separate authenticated `atlas_pilots` query (2-second client poll only on system Atlas; 1.5-second server throttle) reads existing SOL anchors for live same-party/guild pilots across sectors and neutral pilots within the current map's 5,000-unit proximity policy. No client-supplied IDs, full navigation state, or fake local-to-SOL coordinate transform. Party green, guild violet, neutral white; both flat and Orrery show named markers and sensor drawer lists pilots; coincident anchors use diagram-only separation. Private deep-space maps remain private tactical simulations; strategic positions do not imply physical co-location. Correct remote manual player exterior +X-to--Z local basis without changing authoritative physics or Orrery geometry. Added projection, policy and client tests; focused JS marker and rotation checks executed, full CI/precommit and manual multiplayer verification pending. Station avatars and cockpit labels remain future work.

## 2026-11-25 — Persistent guilds (initial milestone)

- PostgreSQL guilds, memberships, invitations; one guild per pilot, unique case-insensitive name, 50 seats including reservations, seven-day invitations, leader/officer/member ranks. Found, invite offline verified pilots, accept/decline, promote/demote, remove, transfer leadership and leave; last leader can disband, otherwise transfer first. Serialize mutations via transaction advisory lock and unique constraints. Private guild chat routes to exact current membership identities, recipient rechecks membership and ignore list. New Guild tab/roster/context invite, /guild text, private history clearing. No fees, treasuries, territory, shared rewards, or guild-owned bases. Guild leader account deletion cascades guild deletion. Live-only chat; persistent membership/invitations, not message history. New migration and tests; focused JS checks executed, full CI and precommit pending, no manual verification or deployment.

## 2026-11-25 — Communications reconnect regression and dedicated CI

- Local targeted run reported 10/11 passing; the global reconnect limiter test exited on its linked channel's intentional `{:shutdown, :left}` before reaching the fifth-message rejection. Unlink that channel before leave, monitor it, and assert its expected exit before reconnecting. Keep the rate-limit assertion intact. Add a dedicated communications workflow using the existing PostgreSQL/OTP/Elixir CI versions and targeted JS checks. No runtime behavior changed. Corrected test and CI execution pending; mix precommit not run.

## 2026-11-25 — Party channel compilation correction

- CI runs 45739169514, 45739169495 and 45739169423 all failed compilation because the local `reply/2` helper conflicted with the imported `Phoenix.Channel.reply/2`. Rename only the private helper and its call sites to `action_reply/2`, preserving response tuples and authorization. No test relaxation or deployment. Full compile and regression verification pending on the corrective commit.

## 2026-11-25 — Online pilots and temporary parties (milestone 2)

- Phoenix Presence lists authenticated communications clients; multiple connections per pilot collapse to one directory entry. Supervised single-node PartyManager serializes six-seat membership, online invitations (60-second expiry), accept/decline, leave, leader removal/transfer and private message routing to registered member processes only. Five-minute reconnect grace; leader succession on leave/expiry. Party state is ephemeral across server/manager restarts. Party chat shares validation/rate limits and server-side recipient ignore filtering. Invite and accept check mutual blocks. UI includes directory, roster, invitation, leadership, /invite and /p; tells remain independent. No guild, party navigation markers, persistence or cluster support yet. Added manager/channel/JS/native tests; focused JS invite/state checks executed successfully, full CI and mix precommit pending, no live verification or deployment.

## 2026-11-25 — Longer player laser reach (playtest)

- Double server-authoritative player beam range from 540 to 1,080 world units (64.8 scene units). Both manual twin-wing beams and locked fire already use the authoritative weapon range. Client instant-preview fallback follows the new range; actual range still comes from the snapshot. NPC range, damage, cooldown, aim geometry and detection radius remain unchanged. The standoff window intentionally widens to 660 units against Dart and 700 against Scow; this makes the prologue encounter easier and may allow fire beyond NPC detection, so live balance needs review. Update mission prompts and range, manual fire and preview regressions. Full CI, mix precommit, installed-client and EC2 acceptance pending. No deployment or version bump.

## 2026-11-25 — Orrery left-button panning

- Left drag pans along the orbital plane at the current zoom and elevation; five CSS pixels distinguish clicks from drags. Keep left-click selection, middle-button orbit, wheel cursor zoom, context menu and double-click focus. Pointer capture and cancellation prevent accidental waypoint selection; update cursor and control hint. Two new focused JS tests executed against the actual helper and binding logic (passed); full CI, mix precommit and installed-client visual acceptance pending. No server physics, network, version or deployment change.

## 2026-11-25 — Preserve VR rendering regression contract before deployment

- Move communications availability update before the existing VR-only synchronization and interpolation pair. CI run 45731346723 had three passing tests and one failed source adjacency assertion. The corrected source satisfies that assertion without changing the regression test, simulation, or renderer. Full CI and mix precommit remain pending; no deployment performed.

## 2026-11-25 — Unified communications and direct tells (milestone 1)

- Global and direct chat share one compact four-tab interface, independent unread counts, bounded per-tab histories and pilot-name actions. Direct tells route via server-owned per-pilot PubSub inboxes; identity is socket-authenticated, exact verified pilot names resolve recipients, and no private message is broadcast to the shared channel topic. Global and direct actions share the existing per-pilot rate limit. Ignore preferences persist in account data; direct delivery checks both sides and global display filters ignored pilot IDs. Commands: /g, /p, /guild, /tell (quoted names supported), /r, /ignore, /unignore. Party/guild tabs explicitly unavailable until membership implementations; no pretend group broadcasts.
- Live-only tells, no offline queue or delivery/read receipt. Global filtering is client-side; no moderation/reporting, friends, or online directory yet. Chat remains outside SBS. Added server privacy/ignore and JS command/history/native markup tests. Full compilation, mix precommit, and multi-pilot installed acceptance pending. No migration, deployment or version bump.

## 2026-11-25 — Global pilot communications v1

- Added an authenticated, region-independent Phoenix chat:global channel on the existing socket. Sender names come from verified socket assigns; only pilot credentials may join. Single-line 280-character/1120-byte cap, control-character rejection, four messages per rolling ten seconds per pilot on the server node, no DB migration. Text is rendered literally. No server history or offline delivery; each client retains at most 100 received messages in memory.
- Shared desktop/browser collapsible midnight-blue chat, unread count and connection status. Keyboard capture and release of held movement/manual weapon inputs on focus prevent chat typing from becoming flight commands; hidden during blocking interactions and SBS rendering. No phone chat, private messaging, moderation/reporting, or cluster-wide rate limit in v1. Requires updated server as well as client; no EC2 deployment or release bump.
- Added channel, JS and native markup regression tests. Full compilation, mix precommit and two-pilot installed-client acceptance pending.

## 2026-11-25 — Orrery miniature spacecraft and destination beacon

- Reused the current player exterior mesh via shared spacenova_model.mjs; Scow and Dart strategic contacts use their existing geometry selected from authoritative ship_class. Neutral ships are silver, own ship cyan, hostiles red. Free waypoint is a yellow peg with a matching ring/label. Models remain schematic; course-aligned bearings are visual only. Cached miniature groups are resized to bounded screen size and disposed on departure; ray picking traverses their child meshes. Unknown contacts retain a generic marker. No transport, server, physics, or SBS changes.
- Added marker class, bearing and sizing tests. Full build and installed visual acceptance pending.

## 2026-11-25 — Minimal cockpit ship readout

- Replaced the bulky pilot/status card with a 15rem translucent hull/shield bar and actual velocity magnitude readout. Removed redundant pilot, configuration, coordinates, equipment and per-card editing controls. Existing HUD unlock/drag, visibility menu, and minimap remain; legacy saved collapsed state is normalized for the readout. No change to physics, combat, networking or SBS.
- Added shared and native markup regression tests; static ID/reference checks passed. Full Node/ExUnit suites, mix precommit, installer and visual verification pending.

## 2026-11-25 — Fix installer regression gate after docking popup removal

- CI on 51a9b22 reported 56 passing native tests and one failure in native-overlay-visibility.test.mjs: its legacy overlay list still required the intentionally removed docking popup. Replace that expectation with an absence assertion and retain the countdown and all remaining CSP-safe overlay checks. Linux and Windows installers had been skipped after the failed test; no new package was produced by those runs. Full CI and installed visual acceptance of this correction pending.

## 2026-11-25 — Remove redundant Green Starbase docking popup

- Removed the approach instruction panel, immediate-docking button and their client-only handlers from the shared cockpit. The server's automatic five-second stationary docking hold, countdown, collision warnings, docked interior and launch controls remain intact. The existing server manual-docking endpoint is unchanged; it is no longer exposed through this popup.
- Added shared and native markup regression tests. Static ID/reference checks passed; Node suite, mix precommit, installer rebuild and manual docking verification pending. No server changes, version bump or deployment.

## 2026-11-25 — Cursor-anchored Orrery zoom

- Mouse wheel now dollies toward the cursor's scene ray: visible object surfaces, offset labels at object depth, or the orbital plane for empty space. A camera-facing plane bounds near-horizon picks. The orbit target translates with the camera to keep the anchor projected at the same screen position. Existing camera limits, keyboard zoom, reset, gameplay coordinates and server authority are unchanged.
- Added regression tests for projection invariance, distance bounds and reversible zoom. 28 isolated mathematical cases passed in the authoring runtime; repository Node suite, mix precommit and installed-client visual verification not run. No version bump or deployment.

## 2026-11-25 — Installed headset relay: no command-line configuration

- Opening the HMD panel selects the already discovered private HTTPS headset IPv4 and binds port 4455 on that exact interface. The optional developer bind override must match. No wildcard/public/loopback bind, no listener at app startup, no TLS downgrade. Existing trusted local Phoenix certificate/key are discovered in the standard app config directory or the existing ~/SpaceNova checkout. A native Certificate setup button selects and validates a certificate/key pair once and saves only local file paths; retry requires no relaunch or environment variables. Existing Phoenix pairing is preserved on relay failure.
- The trusted HTTPS phone page on the same LAN IP:4443 and phone CA trust remain prerequisites for the optimized local stream. Public EC2 phone origins retain direct Phoenix connectivity; fully automatic trusted certificate provisioning and local asset serving for arbitrary installations remain separate work. No secrets bundled or transferred. Added Rust address validation and native markup/IPC checks; full builds and Galaxy acceptance pending.

## 2026-11-25 — Fix SVG layer obscuring the installed 3D Atlas

- The overhead map is an SVGElement, not an HTMLElement. Setting its `.hidden` property did not set the DOM `hidden` attribute required by the CSS, leaving the opaque overhead layer above the 3D scene. Toggle the actual attribute on mode changes and regression-test SVG attribute semantics. Preserve the previous native first-frame guard and overhead fallback. Installed-client visual verification pending.

## 2026-11-25 — Installed-client orrery visibility recovery

- Keep the functional overhead map visible until an initial 3D frame is confirmed. On native clients, retain the WebGL drawing buffer and present via a regular 2D canvas, validating the first frame's solar-center pixel; use explicit stacking and the same high-performance GPU preference as the cockpit. Guard against zero draw calls, context loss and rendering exceptions. Show the failure reason and restore the overhead chart rather than leaving an interactive blank viewport. Disable invisible picks before first frame. Added mode transition tests.
- This is a defensive fix for a reported blank installed-client viewport, not a verified diagnosis of WebKitGTK. Installed GPU verification and complete tests pending. No simulation, transport, package identity or release version changes.

## 2026-11-25 — SpaceNova 3D Solar Orrery

- Added a locally rendered Three.js orrery with a tilted camera, shaded schematic planets, Saturn rings, thin cyan-blue orbit paths, midnight/nebula backdrop, labels, player and server-positioned station/contact markers and schematic route indicators. Left click selects, right click opens existing route actions, middle drag rotates, wheel zooms and double-click focuses; reset and keyboard camera controls are available. The overhead chart remains available and is the fallback if WebGL initialization fails.
- Reuses the existing reversible SOL chart projection and authenticated navigation callbacks. No protocol, physics, ephemeris, or SBS changes. Sensor contacts without a supplied position remain in the existing contacts panel; no invented locations. Routes are diagram indicators, not predicted obstacle-avoidance trajectories. Planet markings and distances remain schematic.
- Added shared landing-page color tokens, actual SVG icons for the native toolbar, context-sensitive flight actions and suppressed the redundant closed NET tab in Atlas. Preserved existing flight handlers and settings.
- Added projection/camera and native markup regression tests. Source integration checks passed; automated suite, asset build and GPU/browser/manual verification pending. No version bump, deployment or Mix formatting.

## 2026-11-25 — SpaceNova Atlas command layout

- Organized the shared Atlas into a compact SpaceNova header, live connection state, left pilot command toolbar and top-left settings disclosure. Existing inventory, loadout, sensor contacts, mouse preferences, headset, HUD reset, diagnostics and logout controls retain their original handlers. Pilot and mission readouts use existing authoritative player/story data.
- Restyled the right instrument stack with translucent midnight-blue surfaces; existing target selection, transit and draggable instruments remain intact. Native markup conversion recognizes the new icons. No changes to simulation, gameplay transport, SBS overlays or cockpit flight controls.
- This is the Atlas organization milestone, not a full cockpit redesign. Native equipment editing remains at its existing limitation; mission toolbar is read-only while existing story decisions remain in the cockpit. Graphics/audio settings and expanded context panels are not yet implemented.
- Added shared markup and native packaging regression checks; static control-ID checks passed. Node/ExUnit suites and visual verification pending. No release or deployment.

## 2026-11-25 — SpaceNova native pilot authentication

- Native Play/sign-in now uses the same staged artwork, logo, title stylesheet and angular action button as the launcher, with a translucent right-side login card and responsive sizing.
- Preserved the native auth form IDs, password handling, server selection, recovery, launcher return, token lifecycle and initial gameplay visibility. Changed only the visible native window title to SpaceNova; package/update identity remains SpaceNova.
- Added native markup and styling regression checks. Static source/ID checks passed; Node suite, Tauri rebuild and manual login verification pending. No new release version or deployment.

## 2026-11-25 — Unify the installed SpaceNova launcher with the web title screen

- Replaced the bundled desktop launcher's old two-column console with the approved SpaceNova artwork, wordmark and Play/Create account controls. Both launch surfaces use the same title CSS and static artwork. Native staging now explicitly bundles the shared CSS and background, including the SVG fallback, without runtime downloads.
- Moved server selection, diagnostics, update and preview tools into the top-left settings menu. Existing native proxy form, Rust commands, local IPC boundary, package identity and standalone game launch are preserved.
- Updated launcher markup, branding and offline staging regression tests. Static control-ID checks passed; Node suite, Tauri build and manual desktop verification pending. No new release version or EC2 deployment.

## 2026-11-25 — Restore native proxy settings in title menu

- Moved the installed client's existing system/SOCKS5 proxy selector, host, port, tunnel override notice and save/restart flow into a top-left translucent, intrinsic-width hamburger menu. Existing Rust validation, persisted settings and local-only IPC capability are unchanged.
- Browser title screen explains where native proxy configuration lives; no remote IPC or browser proxy bypass introduced.
- Added markup and capability regression coverage; local Node suite, Tauri build and real proxy/restart verification pending. No Mix formatting or deployment performed.

## 2026-11-25 — SpaceNova title settings menu

- Removed duplicate Pilot Sign In; Play still routes guests to login and authenticated pilots to the cockpit.
- Added a reusable top-left settings popover, intrinsic-width translucent midnight-blue panel, and a browser network section with current origin and on-demand same-origin HTTP connection check. Native proxy controls remain in the Tauri launcher; browsers manage their own proxy settings.
- Added homepage DOM and Node network-check regression coverage. Full local test/build and visual verification pending; no Mix formatting or deployment performed.

## 2026-11-25 — SpaceNova public title screen

- Replaced the public homepage with a responsive cinematic title screen and styled SpaceNova wordmark. Guest actions use existing login, registration and recovery routes; authenticated actions use play, equipment and logout.
- Install the approved `spacenova-space.webp` at `apps/spacenova_web/priv/static/images/landing/` before deploying. The original `sol-approach.svg` remains a CSS fallback while the binary artwork is pending. No runtime names, native clients or game protocol changed.
- Updated guest homepage DOM regression test. ExUnit, asset build and live visual verification are pending; no Mix formatting performed.

## SBS headset bandwidth overlay removal (2026-11-24)

The per-eye RX/TX cards have been removed. The headset regression check now covers their absence. All 25 focused headset and bandwidth tests passed. Galaxy S21 visual verification is pending.

## Trade Exchange (2026-11-23)

- [x] Sell looted cargo and buy common goods at Tarek Sol's Trade Exchange,
      fixed tight prices, buy above sell (no same-desk arbitrage).
- [ ] Run `mix test` on a machine with Hex access (not run in the session
      that built it).
- [ ] Manual verification in game: dock, walk to Tarek, sell seized cargo,
      buy goods, hold/credit limits. Not yet performed.
- [ ] A second market (another station or a hauling mission) with its own
      prices, so bought cargo can be traded for profit.

## Mouse steering and SBS headset (2026-11-22)

- [x] Full-screen virtual-joystick mouse steering with a faint steering line
      on the laptop, replacing idle-timer rate steering.
- [x] Steering line relayed to the SBS headset through the LAN visual pose
      and the Rust allowlist; drawn ship-fixed with a tip dot.
- [x] Headset own-ship view predicted from relayed body rates between LAN
      poses, removing scenery judder while turning (simulation-tested).
- [x] One-Euro filter on handset head tracking (constant shimmer when still).
- [ ] Manual verification on the S21: headset line visible, view steady when
      still and smooth while turning. Not yet performed; read the FPS / SLOW /
      HEAD HZ diagnostic line. If FPS is low or SLOW high, lower the headset
      pixel ratio before considering a native Android viewer.
- [ ] Remove the temporary `STICK LINE` headset diagnostic once verified.
- [ ] Optional: drift-back-to-centre setting for the virtual joystick.

## Headset usability (2026-11-21)

- [x] Gaze-reachable death recovery. The headset had no death handling at all;
      a pilot who died in an HMD was stranded, because the respawn panel and
      button existed only in the laptop client.
- [x] Gaze-reachable surrender choice: release, seize the hold, or keep
      firing. Without it an HMD pilot could not complete prologue step 6, which
      instructs them to accept the surrender and seize the hold.
- [ ] Throttle is mouse-wheel only (`FlightControls.wheel/1` is the sole writer
      of `this.throttle`), so a headset pilot cannot move without finding the
      scroll wheel blind. This is the real headset blocker, not Ctrl+E. Options
      weighed: keyboard throttle keys plus a single-key mode toggle (cheap,
      everything touch-findable), or gamepad support through the existing
      `flight_controls` payload (best ergonomics, new input path, no channel
      change). Decide before more headset content lands.
- [x] Reachable flight-mode switching in the headset: a gaze icon relaying a
      named intent to the laptop, which applies it through the same
      FlightControls the keyboard drives. Resolves the contradiction introduced
      by prologue step 6, which tells HMD pilots to press Ctrl+E.
- [ ] Audit the rest of the prologue for keyboard-only instructions.

## Flight model and combat balance (2026-11-21)

Design settled and recorded in `docs/flight-combat-balance.md` with the
derivations. Balance is a hard requirement for this game; the figures there
were measured against the code, not estimated. No code has changed yet.

- [x] Measure the combat baseline and establish where the current numbers break
      (shield gains cap at 4.8x, the LF laser line runs to 20x, reverse equals
      forward in both flight modes, Newtonian is dominant on every axis).
- [x] Envelope parity: Newtonian ceiling dropped from `speed * 1.5` to
      `speed * 1.0`, and acceleration now comes from the hull's `acceleration_g`
      scaled by one constant, giving 64 u/s^2 for the SpaceNova instead of 480.
      The velocity vector swings at 11.4 deg/s against a 44 deg/s nose, so
      momentum lags behind pointing and the two modes finally differ.
- [x] Fixed the mode-switch handbrake: entering cruise kept the along-nose
      component and deleted the rest instantly and for free. The lateral part
      is now carried as `Entity.drift_velocity` and bled off at the drive's
      thrust — 320 units/s now takes 5.1 seconds to shed instead of one tick.
- [x] Added `reverse_factor` to `Core.Ships.Ship` as per-hull game data, 0.33
      on the SpaceNova, applied in cruise only. Full reverse is now -105.6
      rather than -320. Newtonian is deliberately untouched: velocity and
      facing are independent there, so reverse is not a quantity to cap.
- [ ] Raise the Dart above the SpaceNova's 320 movement speed, per the project's
      own Space Rogue source data (Dart 0.30 g against the SpaceNova's 0.20 g),
      then re-tune prologue step 6 around a firing pass rather than a static
      band hold.
- [ ] Add a CI balance band property test: every purchasable fit on a hull must
      need 5 to 20 s to kill its tier-appropriate opposition, and must still be
      killable within 60 s. Hang it on `mix precommit`.
- [ ] Gate the legacy LF and SG equipment lines on hull class rather than
      rescaling or retiring them.
- [ ] Wire up `cargo_pods`, which is currently display-only: the equipment page
      promises a hold expanding from 4 to 8 and nothing can act on it.
- [ ] Decide the braking rate. The implementation slows down at the same thrust
      it accelerates with, so a full stop from top speed went from 0.83 s to
      5.0 s. Braking at the retro rate would be three times slower again.
      Affects station approaches most; needs a cockpit to judge.
- [ ] Equipment unlocks (two gates: a story-granted authorization token, then a
      credit purchase) and the Ilya Quill outfitter transaction.
- [ ] Open numbers before building: time to top speed, the Dart's speed, and the
      long-run credits per delivery run that the price curve scales from.

## SpaceNova rename validation (2026-11-21)

- [x] Remove remaining Space Nova references from docs, CI workflow files,
      scripts, Tauri client and config; rename workflow/doc/script filenames.
- [x] Run existing JavaScript and Tauri tests (401 and 42 passing), plus the
      Python release/deploy script tests (7 passing).
- [ ] Run mix compile --warnings-as-errors, mix test, and mix assets.deploy
      (not run: no Elixir toolchain in the rename environment).
- [ ] Back up/migrate development databases; verify production DATABASE_URL.
- [ ] Point `spacenova.info` DNS at the EC2 host and issue its TLS
      certificate before the next production cutover; `spacenova.ddns.net`
      is no longer referenced anywhere in the tree.
- [ ] Rename `SPACE_NOVA_*` to `SPACENOVA_*` in the EC2 systemd environment and
      in the local deploy shell environment; there is no fallback to the old
      names, so deploys and TLS startup fail until this is done.

## Green Starbase modular graphics pass (2026-11-08)

- [x] Retain existing server-authoritative station rooms, doorways, NPC kiosks and SBS pairing.
- [x] Introduce a shared local Three.js modular-art layer with tiled PBR metal floors,
      segmented wall skins, vents, conduits, recessed light strips, equipment racks,
      kiosks and Green Starbase signage.
- [x] Keep this visual layer separate from the walkable bounds, avoiding simulated
      client-side collision authority or adding asset-stream traffic to Phoenix.
- [ ] Validate rendering/frame pacing on Pop!_OS Tauri and Galaxy S21 SBS.
- [ ] Import and curate actual Quaternius CC0 modular meshes after asset selection,
      respecting the runtime size/draw-call budget and current collision topology.

# 🚀 SpaceNova Umbrella – Roadmap

## 🎯 Vision
Reference implementation (someone else's project, not ours; archived June 2021):
https://github.com/yusufsahinhamza/darkorbit-cms
Rebuild a modern, scalable SpaceNova server ecosystem using Elixir/OTP, replacing legacy PHP CMS-style architectures with:

- Strong domain modeling
- Real-time systems (Phoenix / Channels)
- Deterministic gameplay state
- Atomic economy + equipment systems
- Clean separation of concerns (umbrella apps)

Inspired by:
- Legacy CMS implementations (PHP-based control panels, game logic coupling)
- Private server ecosystems (equipment, PvP, progression loops)
- Goal: production-grade MMO backend

---

## 🧠 Current Architecture (What We Have)

### Core Domains Implemented

#### ✅ Accounts
- Registration
- Session generation
- Player metadata (credits, uridium, level, etc.)

#### ✅ Inventory System
- Persistent player_equipment
- Structured equipment bag:
  - lasers
  - generators
  - drones (future-ready)
- Helpers:
  - laser_count/2
  - add_lasers/3
  - remove_laser/3

#### ✅ Fleet (Ships)
- player_ships per user
- Ownership validation
- Active ship switching
- Starter ship provisioning

#### ✅ Loadouts (Critical System)
- 2 configs per ship
- Slot-based system:
  - ship slots
  - drone slots
- Fixed slot arrays (deterministic layout)

#### ✅ Equipment Engine (Major Milestone)
- Equip / unequip
- Slot validation:
  - bounds
  - capacity (ship-specific)
- Inventory integration:
  - consume on equip
  - return on overwrite
- Atomic transactions via Ecto.Multi

#### ✅ Preferences / Titles
- Player settings
- Titles ownership + selection

---

## ✅ Completed Milestones

### Repository-generated artifact hygiene

- [x] Remove the five accidental empty Phoenix asset-root files and the empty
  root npm lockfile without changing either real npm package lockfile.
- [x] Reproduce and checksum all 31 tracked Phoenix digest/compression outputs
  with `mix assets.deploy`, then remove only those generated copies while
  preserving every undigested original artwork/static input.
- [x] Ignore compiled Phoenix bundles, the digest manifest, gzip copies,
  32-hex fingerprint copies, and the identified command-token files.
- [x] Preserve `mix.lock`, both package-scoped npm lockfiles, the Tauri
  `Cargo.lock`, source assets, configuration, and user data.
- [x] Pass strict compilation, all 358 ExUnit tests, all 253 browser JavaScript
  tests, all 12 Tauri JavaScript tests, the Phoenix asset build, and a local
  unsigned Tauri Linux release build.
- [ ] Resolve pre-existing repository-wide Elixir 1.20 RC formatter drift so
  the complete `mix precommit` alias can pass without an unrelated bulk-format
  change.
- [ ] Decide separately whether Tauri release workflows should enforce
  lockfile-only installs with `npm ci` instead of `npm install`.

### Milestone A — Persistent player domains

- Account registration and authentication
- Inventory, fleet, two ship configurations, preferences, and titles
- Slot-based equipment mutations and starter-ship provisioning

### Milestone B — Persistent-state hardening

- Atomic account provisioning and equipment replacement
- Ownership-scoped mutations, row locks, uniqueness constraints, and database checks
- Concurrent inventory and loadout regression coverage

### Milestone C — Derived stats and authoritative world

- Configurable ship and equipment catalogs
- Pure configuration-aware ship-stat calculation
- Supervised sector `1-1`, sessions, bounded server-owned movement, deterministic ticks, and PubSub events

### Milestone D — Authenticated browser flight

- Credential login, signed game socket tokens, and an authenticated Phoenix world channel
- Canvas 2D sector renderer, original placeholder graphics, interpolated authoritative snapshots, and multiplayer movement events
- Playable development pilots seeded for browser testing

### Milestone D.1 — Continuous mouse navigation

- Single-click destination setting remains available
- Click-and-hold continuously steers toward the pointer at approximately 10 commands per second
- Pointer destinations are recalculated as the camera follows the ship
- Pointer capture, cancellation, focus loss, and hidden-tab cleanup are handled safely
- Near-ship and redundant retargets are suppressed to avoid jitter and unnecessary traffic
- The client still sends destination intent only; boundary validation, position, and speed remain server-owned

### Milestone E — Server-authoritative NPC combat

- Configurable NPC catalog with **one Dart pirate fighter** in the Sector `1-1` demo (replacing the initial three Rift Skirmishers); deterministic respawn keeps one live enemy at a time
- Map-owned NPC movement, hull, shields, targeting, bounded AI, destruction, and tick-based respawning
- Pure range, cooldown, shield-absorption, hull-damage, and destruction rules
- Authenticated target/select/fire channel intentions with authoritative multiplayer combat events
- Right-click and accessible nearest-target selection, target HUD, authoritative toggle firing, laser and hit effects, and explosions
- Catalog-defined Phoenix pulse emitter so existing development pilots can fight without inventory grants or duplication

### Milestone E.1 — Classic combat controls and action hotbar

- Left-click NPC selection uses rendered entity dimensions and consumes the pointer gesture before navigation; empty-space click-and-hold flight is preserved
- Selected and engaged targets are separate authoritative states, with explicit engage/disengage commands and idempotent repeated activation
- The map tick automatically fires the server-defined pulse emitter when range and cooldown rules permit, pauses while out of range, and clears combat across destruction, removal, disconnect, and respawn lifecycles
- Engaged player ships visually face their replicated target independently of movement, then smoothly return to navigation facing when combat ends
- Responsive bottom-center slots `1` through `0` use server-defined action data, with X1 ammunition in slot 1 backed by the ship's server-defined pulse emitter and safe empty placeholders in slots 2 through 0
- Ctrl, number-row keys, click activation, Esc cancellation, active/selected/empty/cooldown states, reserved Space behavior, and input-control/key-repeat guards are implemented

Manual browser verification confirmed navigation, NPC targeting, persistent laser engagement, combat facing, and circular combat maneuvering for Milestone E.1. Broader multiplayer browser validation remains deferred.

### Milestone E.2.1 — Modular cockpit HUD and persistent layouts

- Ship status, target information, and the minimap now use one reusable cockpit-window system with unique identifiers, dedicated drag handles, focus ordering, collapse controls, and a window visibility menu
- Unlock/lock editing, Pointer Events with capture cleanup, keyboard positioning, viewport clamping, reset-to-default behavior, and versioned per-player browser persistence are implemented without changing authoritative simulation behavior
- The previous main-canvas minimap was replaced by one dedicated, resize-aware minimap canvas driven by the existing interpolated world entities and authoritative map boundaries
- The ten-slot action hotbar remains anchored at bottom center, outside the movable window layer, with click, number-row, Ctrl, Esc, reserved Space, and cooldown behavior preserved
- Narrow viewports use a horizontally scrollable cockpit dock instead of free-floating windows, keeping panels recoverable after resize
- Automated coverage exercises drag lock state, collapse, visibility, reset, persistence, malformed storage, clamping, resize mode, pointer cleanup/input isolation, keyboard behavior, reduced motion, and minimap projection/lifecycle

The E.2.1 code and automated verification are complete. Manual browser verification of the new cockpit at the target viewport sizes has not yet been performed.

### Milestone E.2.2 — Interactive and scalable minimap

- Locked-HUD minimap clicks and click-and-hold gestures now submit projected destination intentions through the existing pointer-navigation lifecycle while movement positions, speed, validation, and combat remain server-owned
- Visible minus and plus header controls resize the floating minimap in 40-pixel steps from 192 through 520 pixels, with an additional available-viewport clamp
- Minimap width uses the existing version-1 per-player cockpit storage; older payloads retain their complete layout and receive the 272-pixel default, while reset restores and persists that default
- Narrow viewports keep the horizontally scrollable dock sizing, and the selected floating width is retained for the return to floating mode
- JavaScript regressions cover sizing, automatic persistence/reload, legacy layouts, reset, configured and viewport bounds, responsive docking, continuous minimap steering, combat isolation, and cancellation cleanup
- `mix precommit` passes 84 Elixir tests, `npm test` passes 46 JavaScript tests across 37 top-level cases, the 3-test authenticated page file passes, and `mix assets.build` passes

The E.2.2 implementation and automated verification are complete. Manual browser verification was not performed; the full sizing, reload, responsive-dock, minimap-steering, and combat-preservation flow remains required at the supported viewport sizes.

### Milestone E.2.3 — Server-authoritative laser toggle controls

- `Core.Combat.ActionCatalog` now exposes action ID, type, and activation mode; slot 1 is the toggle-mode X1 ammunition action while the Phoenix pulse emitter remains the separate server-owned weapon and cooldown source
- One serialized world toggle powers both Ctrl and slot-1 activation. Toggle-off preserves `target_id`, clears only `engaged_target_id`, and leaves `next_attack_tick` unchanged; Escape still clears selection and engagement
- `ControlLeft` and `ControlRight` are accepted once per physical key press, held repeats and Ctrl chords are ignored, and Space now reports the reserved rocket action as unavailable without firing
- NPC selection remains independent from firing, destroyed targets clear both states, and a newly selected live NPC can start a fresh engagement
- Hotbar active state and `AUTOFIRE`/`STANDBY` presentation consume authoritative engagement state and action metadata, while canvas pointer-down restores gameplay focus without taking keyboard behavior from cockpit controls or editable fields
- Automated regressions cover direct/slot/alternating toggles, stop/resume, clear and destruction lifecycles, sequential NPCs, cooldown preservation, invalid/empty/unauthorized/destroyed/missing-target safety, both Ctrl keys, held-key suppression, Space reservation, action metadata, and all existing cockpit/minimap/navigation behavior
- `mix precommit` passes 87 Elixir tests, `npm test` passes 48 JavaScript tests across 39 top-level cases, `mix assets.build` passes, and `git diff --check` passes

The E.2.3 implementation and automated verification are complete. Manual browser verification was not performed; Ctrl/X1 alternation, stop/resume with the retained target, Space messaging, focus restoration, and two-browser observation remain required.

---

## 🚧 Next Major Milestones

### 1. Inventory Expansion
- Drone equipment slots
- Ammo system
- Stackable vs unique items

### 2. Ship Stats Engine ✅
- Configurable ship and equipment catalogs
- Two configuration-aware loadouts
- Pure derived stats from equipped inventory

### 3. Combat System (initial PvE slice complete)
- Server-authoritative NPC targeting, damage, cooldowns, destruction, and respawning ✅
- Server-authoritative NPC attacks and player damage ✅
- PvP, ammunition, rewards, and player respawning remain future work

### 4. Map / World Layer (initial player-flight slice complete)
- Supervised starting map (1-1)
- Server-owned player positioning and bounded movement
- Configurable deterministic simulation ticks
- Continuous click-and-hold client navigation ✅
- NPC spawning, AI, combat, destruction, and respawning ✅
- Persistent tick-owned player combat engagement and independent combat facing ✅
- Modular local cockpit layout and standalone minimap rendering ✅
- Server-authoritative minimap steering and persistent bounded minimap sizing ✅
- Atomic server-authoritative Ctrl/X1 laser toggling with retained selection ✅

### 5. Real-Time Layer (movement and PvE slices complete)
- Authenticated Channels and sockets ✅
- Connected-player presence and disconnect cleanup ✅
- Movement synchronization ✅
- Targeting, laser, damage, destruction, and respawn events ✅
- Engagement, disengagement, atomic laser toggling, hotbar activation, and replicated combat-facing state ✅

### 6. Economy System
- Shop / purchases
- Credits vs Uridium balancing
- Loot drops
- Auction system

### 7. Progression Systems
- Experience → leveling
- Rank system
- Skill tree
- Drone leveling

### 8. CMS Replacement Layer
- Phoenix LiveView dashboard
- API-first backend
- Real-time updates

---

## 🧱 Architectural Direction

Principles:
- Persistent account state is authoritative in the database
- Live movement and combat state is authoritative in map processes
- Derived values are computed, never stored
- All mutations are transactional
- Systems are composable

---

## ⚠️ Known Gaps

- The E.2.1/E.2.2 cockpit and minimap still require manual browser verification at 1366×768, 1920×1080, 2560×1440, and mobile-sized viewports
- The E.2.3 Ctrl/X1 toggle, retained-target resume, Space messaging, and canvas-focus flow require manual browser verification
- Two-player synchronization and broader multiplayer browser validation remain deferred
- Destroyed player recovery, configurable or consumable ammunition beyond the X1 action identity, rockets, loot, rewards, and PvP are not implemented
- Live map state is ephemeral, single-node, and has no crash recovery or spatial partitioning
- Initial map, NPC, and combat balance values remain provisional
- No anti-cheat layer

---

## ✅ Immediate Next Task

Manually verify the complete E.2.1/E.2.2 cockpit acceptance flow and the E.2.3
combat-control contract at the supported viewport sizes, including minimap
sizing and reload persistence, responsive docking, click-and-hold steering,
Ctrl/X1 alternating toggles, retained-target resume, Space messaging, and
canvas focus restoration. Multiplayer expansion and broader two-browser
validation remain deferred.


## Experimental SBS / 3D presentation (branch `sbs`)
- [x] Introduce optional Three.js 3D cockpit and binocular side-by-side rendering.
- [x] Preserve the existing 2D game and authoritative movement/combat protocol.
- [x] Implement eye-aware pointer projection and a small unit test suite.
- [ ] Run complete build, precommit, and manual stereo browser verification.
- [ ] Introduce server-authoritative 3D motion and 6DOF flight as a separate milestone.
- [ ] Add optional WebXR and true headset-tracked cockpit controls.

- [x] Revise SBS viewport fit after first Firefox screenshot (instrument sizing
  and peripheral framing, plus pure per-eye fit regression tests).
- [ ] Visually recheck the revised cockpit layout in Firefox and headset.


## Navigation Computer V1 — experimental `sbs` branch

- [x] Full-screen SVG map independent of Classic 2D / 3D / SBS view selection.
- [x] Pointer and coordinate waypoint selection (up to eight legs), undo and clear.
- [x] Authenticated `plot_course` and `stop_navigation` commands.
- [x] Server-side atomic route validation, ordered waypoint progression and manual override.
- [x] Screen accessibility and keyboard controls (M, Escape, focus cycle).
- [x] Regression tests for validation, movement, spoofing and map projection.
- [ ] Run `npm test`, `mix assets.build` and `mix precommit` locally.
- [ ] Manually verify course interaction, browser layout, headsets and two-player sync.
- [ ] Introduce genuine 3D sectors, 6DOF flight and Newtonian/cruise modes.
- [ ] Add real hazard-aware navigation, station docking and a stereo in-world chart.


### Genuine space volume — XYZ first, flight dynamics second

- [x] Server-owned XYZ coordinates with bounded positive/negative altitude.
- [x] Deterministic 3D waypoint movement, proximity and NPC chase range.
- [x] Preserve legacy XY snapshot fields while adding explicit XYZ fields.
- [x] Switch the playable modes to single-view 3D and stereo SBS only.
- [x] Move point-and-click course planning exclusively to the SVG sector atlas.
- [x] Add altitude input, spatial route distance and 3D client interpolation.
- [ ] Run local Elixir, Node and browser regression suites for this migration.
- [ ] Next milestone: manual 6DOF yaw/pitch/roll and world-frame translation.
- [ ] After that: assisted Cruise Flight and Newtonian inertia modes.
- [ ] Later: 3D collision, docking, hazards and server-owned static objects.

- [x] Remove Classic 2D flight renderer and retain overhead mapping only in the atlas.
- [x] Regression-test the two allowed cockpit display modes.
- [ ] Verify refreshed compiled assets and live 3D/SBS switching in Firefox.


### Manual pilot controls slice — SBS branch
- [x] Server-owned signed throttle with forward, neutral, reverse.
- [x] Server-integrated 3-axis attitude and pitch/yaw/roll keyboard commands.
- [x] Assisted Cruise Flight and momentum-preserving Newtonian Flight toggle.
- [x] Bounds-safe tick motion; authenticated Channel controls and telemetry.
- [x] Cabin and SBS flight indicators; keyboard and server tests added.
- [ ] Run `mix precommit` and `npm test` on the laptop and test the flight feel.
- [ ] Improve to quaternion-based attitude and body-frame 6DOF handling.
- [ ] Add throttle controls on screen, smoothing, remapping, docking and inertia tuning.

### Solar System Atlas foundation (2026-11-02)

- [x] SOL system overview is the default main Atlas view; the Sun,
  Mercury through Neptune, and Pluto are all visible/selectable.
- [x] One astronomical catalog with mean AU distances and orbital
  periods; compressed visual orbits and optional inner-system detail.
- [x] Preserve Sector 1-1 as a distinct functional XYZ waypoint chart.
  Clicking an AU marker cannot submit an invalid tactical waypoint.
- [x] No change to currently working flight, weapon, Dart NPC or
  authoritative combat simulation.
- [ ] Server-authoritative star-system and celestial body catalog,
  faction ownership and planetary orbital/region models.
- [ ] Define coordinate transformations and ship's astronomical
  position separately from local per-sector XYZ coordinates.
- [ ] Introduce star-system travel, orbital approach and true
  navigable destinations after the above state model is established.
- [ ] Build EncounterDirector using system region, ship contacts,
  navigation progress and factions; do not tie encounters to a
  fixed NPC respawn coordinate.

### Peaceful login and SOL journey V1 (2026-11-02)

- [x] Remove default Sector 1-1 NPC materialization; no hostile Dart on login.
- [x] Retain Dart NPC definition and its authoritative 3D combat behavior
  behind explicit server-only `start_encounter/1`.
- [x] Production encounters do not automatically respawn after destruction.
- [x] Introduce independent, supervised SOL navigation state per pilot.
- [x] Authenticated planet destination selection, system travel progress,
  arrival, abort and server-owned transit broadcasts.
- [x] Atlas display of SOL region, voyage plan and schematic progress marker.
- [ ] Persist current SOL region across full game server restarts (database).
- [ ] Associate the player's physical ship with orbital region/planet sectors.
- [ ] Implement proper navigation transitions into and out of local flight.
- [ ] Dynamic encounters with NPC-v-NPC skirmishes, contact discovery,
  faction relationships, piracy and neutral traffic.
- [ ] Ephemeris/orbital positions, credible transfer paths, game-time scaling.

### Living universe / first neutral contact (2026-11-03)

- [x] Add an independent Earth–Mars commercial freighter with stable runtime
  identity, scheduled route, reason for travel, manifest and return cargo.
- [x] Advance civilian traffic on the system clock without requiring players.
- [x] Detect nearby vessels using server-side compressed-SOL distance and
  expose contacts to the correct authenticated pilot only.
- [x] Display sensor contacts in the Atlas and allow server-validated
  non-hostile hailing without changing cargo or itinerary.
- [x] Keep pilot navigation, sector combat and tactical NPC spawning separate.
- [ ] Make traffic, missions, cargo and voyage position survive server restarts.
- [ ] Instantiate contacts as shared local tactical encounters with relative
  entry positions, extraction boundaries and reconciliation on exit.
- [ ] Add physical outcomes: trade, rescue, piracy, faction response and
  persistent cargo-delivery consequences.

### Planetary cockpit visualization V1 (2026-11-03)

- [x] Server-authored planetary visual metadata, including true mean
  radii and an explicit visual-only approach/orbit preview stage.
- [x] Three.js camera-relative planet rendering with physically correct
  apparent angular diameter, cloud textures, lighting and atmosphere,
  without widening tactical camera clipping or sector bounds.
- [x] In both standard 3D and SBS, show the actual SOL destination
  growing through cruise and large on arrival (Venus 65° of 70° FOV).
- [x] Keep the planet at a stable world bearing when the ship turns;
  provide a visible cockpit label explaining the preview.
- [x] Add server geometry/navigation and client projection/render tests.
- [ ] Replace visual staging with server-owned, physically meaningful
  planet-centered orbital frames and safe 3D approach spawn positions.
- [ ] Make local ship thrust change its true planet-relative position
  and visible altitude; implement planetary collision/atmosphere rules.
- [ ] Preserve simultaneous multiplayer observers, tactical traffic,
  and clean entry/exit between SOL cruise and local orbital flight.

### Sub-light interplanetary cruise V2 (2026-11-02)

- [x] Explicit `:conventional` vs `:interplanetary_cruise` propulsion states.
- [x] Independent server-owned, compressed system-level ship position
  computed from drive speed and the same one-second multiplayer clock.
- [x] Travel budgets approximately 3–5 minutes inner system, 10 minutes
  Jupiter, 15–22 minutes outer system, without FTL or time compression.
- [x] Disable conventional flight/combat commands during interplanetary cruise.
- [x] Atlas shows current drive, system cruise speed, distance and ETA.
- [x] Cover concurrent players, ticks, position, duration, and command
  isolation in regression tests.
- [ ] Integrate local cockpit movement/velocities into an authoritative
  system-level ship position at sector boundaries.
- [ ] Generate safe semi-random planetary approach positions and real
  celestial bodies in their local sector centers.
- [ ] Preserve the actual midcourse position when abandoning cruise instead
  of restoring the departure region.
- [ ] Implement drive acceleration/deceleration and possible interception.


### Planetary orbital regions V2 (2026-11-03)

- [x] Nine independently supervised SOL planetary tactical regions,
  including Earth, plus an isolated legacy `1-1` combat test fixture;
  server-owned map identities and join validation.
- [x] Arrival side derived from the incoming SOL voyage, with deterministic
  pilot staggering and heading toward the actual planet centre.
- [x] Separate local provisional-kilometre coordinates from compressed
  system-wide cruise coordinates, preserving one shared map per planet.
- [x] Automatically transfer the pilot's Phoenix channel on arrival,
  update the local Atlas bounds and keep SOL navigation broadcasts global.
- [x] Real planetary mean radii, camera-relative planet rendering and
  a server-controlled exclusion sphere, now lethal when crossed.
- [x] Remove the four original procedural test asteroid spheres and
  relocate the starfield around the camera in large maps.
- [x] Add directional arrival, region routing, collision and view tests.
- [x] Send live Earth pilots to `sol:earth` with a real-radius map,
  retaining the old `1-1` first-login spawn only under test configuration.
- [ ] Preserve active hull/shields/loadout and physical orbital coordinates
  across region transitions, disconnects and full server restarts.
- [ ] Implement trajectory-preserving interplanetary handoff, orbital
  velocity/gravity, planet rotation, real docking and atmospheric entry.
- [ ] Add permanent stations, asteroid fields and contextual traffic
  in the respective planetary regions.


### Fatal planetary impact V1 (2026-11-03)

- [x] Replace the old harmless orbital-volume clamp with a server-owned
  lethal impact boundary at 1.08× the planet's actual mean radius.
- [x] Use swept 3D segment-sphere intersection to prevent high-speed
  tunnelling during manual flight or local plotted autopilot.
- [x] Zero hull, shields and momentum; mark destroyed and clear targets,
  waypoints and NPC pursuit; broadcast a single planetary-death event.
- [x] Show a planet-named crash message and release pointer lock on death.
- [x] Add pure and live map integration tests for normal approach,
  first impact, fast through-crossing and safety of other flight modes.
- [ ] Add escalating proximity/collision alerts and gravitational effects.
- [ ] Implement controlled respawn or rescue/recovery workflow for pilots.
- [x] Enable identical lethal collision and proximity warning behavior
  for Earth and every other SOL planetary region.


### Planetary proximity warning V1 (2026-11-03)

- [x] Server-owned CAUTION (1.55× lethal radius) and CRITICAL
  (1.20× lethal radius) proximity bands for all nine orbital maps.
- [x] Publish one event per zone change, including retreat to safety,
  without emitting a warning every 100ms simulation tick.
- [x] Include current per-pilot 3D collision clearance and warning level
  in world snapshots for late join/reconnect recovery.
- [x] Add amber/red cockpit alerts and corresponding stereoscopic in-world
  HUD warnings; hide the flat warning in SBS.
- [x] Test thresholds, 3D altitude, transition suppression,
  in-range join snapshots and complete caution→critical→clear flight.
- [ ] Add optional configurable warning audio.
- [ ] Add recovery/respawn mechanics, planetary approach autopilot
  protections and realistic atmospheric/orbital physics.

### Planet hazard parity across SOL and future catalogue extension (2026-11-03)

- [x] One physical radius source in the authoritative SOL catalogue.
- [x] All nine navigable worlds, **including Earth**, receive the same
  region-local kilometres, approach-direction arrival, caution/critical
  alerts, lethal swept collision and destroyed-ship protocol.
- [x] First Earth gameplay session enters `sol:earth`; the original
  `1-1` sector is retained only as an explicit test-only fixture.
- [x] Planetary region sizing can expand automatically for very large
  future planets; no special collision handler per body.
- [x] Generic future planet-ID syntax and procedural texture fallback.
- [x] Add full nine-planet map-server integration crash parity test plus
  fresh-Earth safe-arrival and catalogue radius regression tests.
- [ ] Build multi-system celestial catalogue and separate cross-system
  travel/wormhole transitions (future phase, not part of this release).
- [ ] Add destruction recovery and persistent ship state between sessions.


### Living SOL close-pass encounter V1 (2026-11-03)

- [x] Six independent, scheduled traffic vessels with distinct routes,
  purposes, manifests and return journeys, simulated without players.
- [x] Encounter opportunities derive from **real** intersecting SOL routes,
  relative velocity, departure time and fixed close-approach radius.
- [x] Announce a close pass once per pilot per vessel voyage, isolate pilot
  events over Phoenix and include current flyby in reconnection snapshots.
- [x] Show a 3D traffic ship in normal/SBS cockpits using real SOL relative
  bearing and distance-dependent visual magnification.
- [x] Provide Hail and Dismiss; private manifest requires server-checked
  authenticated hailing. Do not spawn NPCs or expose cargo on passive scans.
- [x] Extend traffic, navigation, event privacy, and cockpit geometry tests.
- [ ] Design a persistent **shared tactical encounter instance** at true
  relative vessel coordinates, with voluntary intercept/approach and rejoin
  to original sublight trajectory.
- [ ] Add lawful/hostile dispositions, distress requests, NPC-v-NPC
  conflicts, escorts, weapons and consequence/reputation systems.
- [ ] Persist traffic schedules and pilot encounter state across restarts.
 
### EncounterDirector V1 — server-owned classification (2026-11-03)

- [x] Classify already-observed strategic contacts as neutral flyby,
  patrol attention or hostile contact, with no NPC spawning.
- [x] Bind faction-owned Venus patrol to ZOC and provisional server-only
  standing threshold; leave missing standing neutral.
- [x] Emit pilot-specific classified encounter snapshots/events without
  stopping cruise; label classifications in the normal cockpit panel.
- [x] Add unit and navigation event regressions for classification.
- [ ] Integrate durable player-faction reputation and lawful NPC disposition
  changes; default traffic remains non-hostile.
- [ ] Add shared tactical encounter instances, voluntary/forced interception
  and route-safe resumption; policy labels do not start combat.
- [ ] Run Mix/JS suites and manually verify 3D + SBS UI in a live browser.


### Encounter decision hold V1 (2026-11-03)

- [x] Freeze only the involved pilot's strategic cruise progression upon
  a real server-owned close pass; all other ships and traffic keep moving.
- [x] Retain a pilot-scoped pending decision across channel reconnects.
- [x] Reject spoofed encounter identities, unsupported choices, premature
  course aborts and repeated resolutions.
- [x] Show a modal with Hail and Ignore / Resume actions, including an
  SBS per-eye version, while retaining real sensor-range validation.
- [x] Add deterministic navigation and authenticated-channel regressions.
- [ ] Execute Mix/asset suites, build assets, and visually verify normal 3D
  and SBS flows in a real browser/HMD.
- [ ] Introduce physical voluntary/forced interception, shared tactical
  instancing and ship-state-safe resumption, including NPC motion policies.
- [ ] Persist paused voyages and NPC traffic across full server restarts.

### SBS development LAN listener (2026-11-03)

- [x] Bind Phoenix dev endpoint to `0.0.0.0:4000` by default to support a
  headset/phone connecting to the laptop over trusted LAN Wi-Fi.
- [x] Provide `SPACENOVA_LOOPBACK_ONLY=1` opt-out for laptop-only debugging.
- [ ] Verify remote HMD pairing from another device and review production
  origin/security rules before any public hosting.


### Encounter popup reliability and paired HMD notification (2026-11-03)

- [x] Open the existing laptop encounter modal as soon as the authenticated
  first-contact event arrives, without waiting for a navigation snapshot.
- [x] Restore held decision state from navigation snapshots on reconnect;
  block underlying Atlas focus until decision is resolved.
- [x] Mirror read-only, authenticated close-pass status to the paired
  headset in both SBS eyes while the helmet is in cockpit mode.
- [x] Add unit tests for per-eye rendering and channel tests for
  privacy filtering and read-only commands.
- [ ] Run tests, build assets, and manually verify both displays.
- [ ] Add authorized VR controls for choices only if/when the helmet is
  upgraded from a read-only viewer to an authenticated input device.

### Reliable procedural SOL encounter traffic (2026-11-03)

- [x] Retain the six existing scheduled traffic ships.
- [x] Launch a real, shared, server-owned vessel along a converging lane for
  the current playtest's interplanetary voyages; randomize type and phase.
- [x] Prevent population growth beyond 32 added vessels; expire each after
  15 minutes while retaining scheduled ships.
- [x] Preserve a pending pilot's established hail connection after physical
  sensor separation, without permitting arbitrary remote hails.
- [x] Add regression tests for a fresh corridor with no existing fleet,
  bounded spawning, contact selection and travel resumption.
- [ ] Execute tests and verify Earth–Venus popup on laptop/paired headset.
- [ ] Tune actual encounter chance, route density, sector/faction hostility,
  and implement shared tactical combat interception.



### SOL tactical encounter handoff (2026-11-03)

- [x] Allow Engage for held hostile and patrol contacts only; retain Hail
  and Ignore/Resume for ordinary neutral flybys.
- [x] Validate encounter ID and session on server before entering combat;
  prevent forged entry and resuming a voyage during an active fight.
- [x] Spawn a Dart-class NPC under contact's callsign in the pilot's current
  authoritative orbital map, near the live ship and outside planetary
  exclusion geometry. Use current planet visuals for collision clarity.
- [x] Permit local cockpit movement and weapon use during tactical hold,
  while retaining SOL voyage position/progress and multiplayer isolation.
- [x] Server-check NPC destruction before victory; permit explicit retreat,
  clean up enemy and target locks, resume original travel.
- [x] Route paired read-only HMD world subscriptions to actual orbital map.
- [x] Add core and Phoenix channel regression tests including auth and
  rejected client-originated victory.
- [ ] Execute full Mix/JS suites and verify laptop plus headset gameplay.
- [ ] Build a true isolated mid-voyage tactical arena rather than temporarily
  using the pilot's current planetary combat map.
- [ ] Implement pilot defeat/respawn, battle rewards, independent ship models,
  trade scene choices, and faction-specific patrol interception.

- [x] Cancel a defeated pilot's held SOL course on authoritative destruction
  and prevent a dead pilot from invoking a fake defeat or retreat.
- [x] Render tactical Dart variants as the actual 3D Dart ship model.
- [ ] Implement final death/respawn UX and economic consequences.


### Neutral trader attack choice (2026-11-03)

- [x] Offer Attack vessel for neutral SOL close-pass contacts, in addition
  to Hail and Ignore / Resume.
- [x] Validate the exact server-owned neutral encounter and pilot session
  before entering a local 3D tactical fight.
- [x] Make neutral tactical opponents passive until a confirmed damage hit;
  retain proactive hostile raider behavior.
- [x] Add UI action-choice tests and headless tests for retaliation, close
  pass, authorization, and voyage resumption.
- [ ] Run Mix/JavaScript suites and verify laptop plus SBS headset.
- [ ] Implement actual trader ship visuals and AI/behavior beyond the
  existing Dart-class tactical placeholder.
- [ ] Add standing/reputation penalties, faction-law response, cargo/loot,
  and rewards for attacking civilian traffic.


### Scow merchant hull implementation (2026-11-03)

- [x] Register a separate Scow NPC type with reference-grounded 210 armor
  and Garnet 10-class laser and provisional balance values.
- [x] Assign server-owned Scow identity to independent traders, couriers
  and scheduled merchant traffic without changing their routes or cargo.
- [x] Spawn actual Scow combat opponents via authenticated neutral SOL
  encounter handoff, while hostile fighters retain the Dart placeholder.
- [x] Create and render an original blue low-poly cargo vessel in normal
  cockpit and SBS phone headset with existing target selection geometry.
- [x] Add model and simulation tests for class identifiers, hull, damage
  and SOL encounter mapping.
- [ ] Verify full Mix/JavaScript test suites and live laptop/HMD gameplay.
- [ ] Implement NPC captain doctrine: flight, surrender, radio threats,
  variable morale and faction standing/reputation penalties, rather
  than assuming every attacked Scow fights to destruction.
- [ ] Implement larger Tanker merchants as a separate hull with stronger
  defenses; add salvage and transferred cargo after surrender/defeat.


### Scow graphics verification and impact orientation (2026-11-03)

- [x] Replace generic gray SOL close-pass preview with actual Scow
  merchant mesh (Dart for fighter contacts) using shared model factory.
- [x] Preserve Scow preview from `pending_encounter` during pilot hold.
- [x] Publish an authoritative `ship_class` in tactical map NPC snapshots;
  render identical class in laptop and paired SBS phone.
- [x] Display selected NPC class in the cockpit target readout.
- [x] Add model-switch, pending-contact and ship-class regression tests.
- [ ] Run full JS/Elixir test suite and check actual headset graphics.
- [ ] Track authoritative NPC heading and calculate front/aft impact arc
  from server-side 3D weapon hit geometry, not browser-derived positions.
- [ ] Replace pooled shields with forward/aft shields and original
  class-based mitigation, including Scow Aft-1.
- [ ] Add component damage (engines, beam, missiles, shields, ECM),
  persistent system status, handling penalties and TAC presentation.
- [ ] Separate cosmetic model hit markers from server-owned damage outcomes.


### Merchant voyage-aligned tactical movement (2026-11-03)

- [x] Stop using the four-corner legacy NPC patrol for merchant encounters.
- [x] Carry the existing shared SOL origin/destination through the
  authenticated encounter into the tactical map.
- [x] Project a short straight merchant transit lane using its real
  strategic bearing, deflecting only to avoid planet impacts/map edges.
- [x] Keep neutral Scow flight moving while defensive turret fire uses
  server-confirmed damage; do not make it chase the attacking pilot.
- [x] Publish stable course heading to desktop and headset renderers.
- [x] End combat on Scow lane exit, remove the local NPC, clear target locks,
  and resume the owner's SOL voyage even after losing the client connection.
- [x] Add pure route geometry and AI tests plus world-level escape tests.
- [ ] Run Mix and asset tests, then verify moving Scow in laptop and headset.
- [ ] Move combat to a genuine mid-space battle bubble tied continuously
  to shared strategic ships; reconcile ship death, cargo, and encounters.
- [ ] Add merchant captains' flee, surrender, defend, and radio responses,
  informed by morale, player threat and ship damage.


### SpaceNova, inventory/equipment, and Scow survival (2026-11-03)

- [x] Make default ship 1 the original SpaceNova while keeping existing
  player ownership, two configurations and other purchasable hulls.
- [x] Set starter Garnet to 10 and base armor to 300; four-tonne cargo
  capacity, Forward-1 shield, missile tube, .20G, and 45°/s as metadata.
- [x] Add Beryl/Sapphire replacement laser rules for SpaceNova hardpoint;
  preserve additive multi-laser loadouts for later ship classes.
- [x] Expose authenticated server-owned equipment inventory and C-1/C-2
  layout at /equipment, with atomic fitting and account-scoped activation.
- [x] Create persistent server-owned commodity stacks and enforce ship
  cargo capacity under account and inventory locks.
- [x] Make provoked Scows evade at <=80% hull and surrender at <=35%;
  owner can accept surrender with server verification and return to SOL.
- [x] Protect surrendered merchants against automatic or manual laser hits.
- [x] Add Core, SpaceNova DB and Phoenix controller/channel regression tests.
- [ ] Run full test/build suites and verify browser/SBS headset gameplay.
- [ ] Replace provisional speed with original SpaceNova acceleration and
  turn dynamics as appropriate to game's tactical speed scale.
- [ ] Add original forward/aft directional shield-class laser and collision
  reduction, subsystem damage, equipment status and repair.
- [ ] Add an actual merchant captain's varied morale, danger appraisal,
  surrender offers and reputation/behavior consequences.
- [ ] Build docking/shipyard purchase, commodity trading and capacity-safe
  cargo transfer from a surrendered/destroyed strategic vessel.
- [ ] Reconcile persistent strategic NPC identity with temporary tactical
  encounter actor before implementing real cargo theft/loot.

### Strategic-to-tactical vessel reconciliation (2026-11-03)

- [x] Give scheduled and procedural SOL ships canonical combat conditions,
  inherited by tactical NPC actors rather than reset at each encounter
- [x] Bind tactical encounters to contact ID and traffic voyage number
- [x] Enforce one active tactical claim per real vessel, even with two pilots
- [x] Reconcile observed hull/shields on retreat, defeat and autonomous escape
- [x] Leave surrendered merchants disabled and destroyed ships as tombstones
- [x] Preserve strategic cargo unchanged and reject duplicate/stale reports
- [x] Keep tactical-claimed procedural contacts alive until resolution
- [x] Cover claim contention, tampering, persistent damage, surrender,
  destruction, and autonomous escape with headless regression cases
- [ ] Run Mix tests and check-only precommit on the Elixir workstation
- [ ] Introduce a genuinely shared mid-space battle bubble with multiple
  pilots targeting the same physical NPC simultaneously
- [ ] Add durable DB snapshots and recovery of in-flight settlement on
  unexpected OTP restarts, plus explicit salvage/claim lifecycle
- [ ] Add authenticated market and cargo surrender transfers using locked
  inventories; do not mint rewards from local combat actors

### Lightweight NPC cognition V1 — Symbrella-derived (planned)

Source: [Symbrella `symbolic_generation`](https://github.com/bushman77/Symbrella/tree/symbolic_generation). Extract **only bounded, reusable symbolic mechanisms**; do not embed the complete Symbrella brain or companion runtime in the MMO.

- [ ] **Structured perception + bounded working memory:** feed server-authorized encounter events (contact, attack, damage, assistance) into a small per-character active context. Adapt the relevant retention/admission ideas from `Brain.WorkingMemory` / `Brain.WM`; no natural-language parsing of game events.
- [ ] **Scoped episodic memory:** adapt `Brain.Hippocampus.Recall`'s scoped, recency-weighted retrieval to structured NPC episodes. Persist only salient encounters, with the remembering **character** identified separately from the strategic ship and tactical actor.
- [ ] **Goal and decision policy:** extract small pure, testable patterns from `Brain.GoalStack` / `Brain.ActionSelector` for goals such as trade, survive, threaten, surrender, and retreat. Produce *intentions*, never direct writes to combat, inventory, navigation, or ownership state; the authoritative game server validates and executes them.
- [ ] **Prewritten dialogue:** render approved lines from the chosen intent, NPC role/personality, and encounter context. Support bounded player dialogue choices; no generative dialogue or LLM.
- [ ] **First vertical slice:** one merchant captain recalls a prior attack or rescue, chooses an appropriate goal/response, and retains memory across tactical encounters and a server restart. Add deterministic tests for identity isolation, recall, intention validation, and fallback when cognition is unavailable.

**Non-goals for V1:** dictionary/brain-cell import, LIFG language parsing or lambda sentence composition, full Thalamus/ACC/OFC/DLPFC/neuromodulator processes, image/camera input, llama.cpp, and a GenServer per NPC. Keep Symbrella's personal companion identity/memory completely separate. Run cognition outside the map tick; reuse the existing bounded `Core.NPC.AI` for movement/combat, with safe deterministic fallback. Benchmark CPU, RAM, and decision latency before scaling NPC counts.


### Voluntary SOL free-flight cockpit (2026-11-05)

- [x] Atlas cruise represents AI-assisted strategic propulsion and avoids physical debris collision simulation.
- [x] Authenticated pilot can suspend a real SOL journey at the current position for conventional cockpit flight without encountering another vessel.
- [x] Each pilot receives an isolated, empty deep-space region under a supervised DynamicSupervisor; local coordinates never substitute for shared SOL position.
- [x] Returning to Atlas resumes exactly the stored journey and requires a surviving, server-authorized ship.
- [ ] Implement debris entities, swept collisions, physical hull damage and cockpit-only hazards; no random Atlas damage.
- [ ] Upgrade private local maps to shared, location-grounded tactical instances when co-located pilots interact.
- [x] Add channel and headless tests for authenticated entry/exit, remote map authorization, flight controls and ship condition gating.
- [x] Targeted Core, Phoenix Channel, and JavaScript tests passed in [SOL free-flight CI](https://github.com/bushman77/SpaceNova/actions/runs/42067967403) on 2026-11-05.
- [ ] Manually verify browser transition, reconnect, server restart, and SBS headset; full repository suites remain a separate verification.


### SOL merchant cargo seizure and faction consequences V1 (2026-11-05)

- [x] Offer two distinct outcomes after map-verified merchant surrender:
  **release captain** without taking cargo or **seize cargo** and resume cruise.
- [x] Map a real SOL traffic manifest into capacity-limited physical cargo
  crates at a provisional rate of ten strategic units per one-tonne crate;
  retain the source's remaining manifest units.
- [x] Lock the account/inventory, enforce active ship cargo capacity, and
  issue a database-unique claim receipt per vessel and voyage. All item
  identities are restricted to the authoritative cargo catalog.
- [x] Apply the receipt's exact debit to the canonical strategic vessel on
  tactical settlement; reuse the original receipt on interrupted cleanup.
- [x] Add durable, deduplicated SOL faction events and account standings:
  first confirmed neutral merchant hit -12, civilian cargo seizure -18,
  with standing bounded to [-100, 100]. Raider encounters do not incur
  neutral-merchant penalties.
- [x] Refresh SOL encounter policy standing from PostgreSQL upon login, and
  update the in-memory navigation cache after a faction event.
- [x] Show the two choices in the cockpit and add cargo receipts/standing to
  the authenticated Equipment Locker.
- [x] Add isolated tests for catalog conversions, cargo capacity, idempotent
  replay, unrelated-account rejection, out-of-stock claims, faction penalties,
  canonical vessel debit and rejection of forged channel requests.
- [ ] Run database migration, full Elixir/JavaScript suites, build and live
  phone SBS verification on the developer workstation; these changes are
  committed but not locally executed in this authoring environment.
- [ ] Persist/recover the complete SOL navigation and in-flight settlement
  state across a full OTP/host restart. The SQL receipt prevents repeat cargo
  minting, but SOL traffic recovery is a separate consistency milestone.
- [ ] Make faction infractions a first-class map-level event so non-owner
  attackers and disconnect-mid-hit cases are captured without relying on
  the owner's Phoenix channel observing the shot.
- [ ] Add player-selected individual cargo lots, voluntary buy/sell orders,
  planetary dock warehouses, prices, taxes, smuggling inspections and
  law-specific reputation penalties.


### SOL orbital bases and forward refineries V1 (2026-11-05)

- [x] Derive one stable planetary **orbital base**, **forward refinery** and
  **three named docking bays** from each registered SOL destination
  (Mercury–Pluto, Earth included). The Sun is not a port.
- [x] Create a shared strategic stock ledger with distinct provisional
  industrial profiles and minute-based bounded refinery production.
- [x] Advance merchant traffic and refinery inventories in the same
  Solar Navigation GenServer clock, independent of active pilots.
- [x] Queue traders at full bays, unload their real arriving manifests,
  load outbound requested cargo only from available refinery stock and
  free berths on departure. Trade ships retain vessel/voyage identities,
  damage state and faction; disabled/destroyed vessels do not deliver.
- [x] Debit the origin refinery whenever the global shipping timetable
  or procedural neutral traffic launches a new trader. Previously
  underway seed ships count as starting-world assets.
- [x] Report local orbital-base occupancy only in authorized navigation
  snapshots and on berth changes; avoid remote inventories and full
  station broadcasts on every world tick.
- [x] Publish a fixed, safe orbital site in every planetary tactical map
  and render an original lightweight 3D base in desktop and paired SBS
  cockpit views. No new asset bundle or external download is required.
- [x] Add isolated tests for stock transfers, production, arrival/departure,
  bay queues, future-body station fallback, fixed orbital geometry and
  live Navigation-backed inventory consumption; Node tests cover the
  station pose and camera-relative stereo placement.
- [ ] Run the new ExUnit/Node tests and visually verify the orbital base
  in the real laptop and paired Galaxy SBS cockpit.
- [ ] Render *individual physically docked Scows* at their occupied bay
  coordinates and implement actual ship-to-station approach/docking
  trajectories. Current bay movements are strategic, not tactical
  physics or player-interactive docking.
- [ ] Add ship docking permissions, collision-safe approach corridors,
  port fees, faction-based access, purchase/sale pricing and warehouse
  transaction APIs.
- [ ] Persist refinery reserves, berth leases, production clocks and
  shared merchant state across OTP/server restarts. V1 station state is
  supervised RAM state; account cargo/standing already has its own
  PostgreSQL persistence boundary.


### Green Starbase — independent Earth–Mars landmark (2026-11-08)

- [x] The first independent interplanetary starbase now has a stable,
  server-owned SOL position midway between Earth and Mars. This is NOT
  the nine planetary forward refineries and creates no stock or NPC state.
- [x] Add a distinct green twin-pyramid Atlas icon and selectable, validated
  navigation destination. Pilots travel to its precise position through the
  existing SOL cruise/waypoint system; the server remains authoritative.
- [x] Render a low-poly, 1989-inspired green starbase in the ordinary and SBS
  3D cockpit after arrival. The design has opposing pyramids, an industrial
  central block and a *real open* front-facing docking aperture.
  Geometry lives in the installed desktop bundle, never Phoenix socket
  payloads. It is not a targetable/combat NPC.
- [x] Gate local rendering to a server-validated nearby idle SOL waypoint
  in the correct deep-space flight region.
- [ ] V1.1: station safety collision hull, special open docking corridor,
  proximity warning and speed/orientation approach guidance.
- [ ] V1.2: server-authorized bay entry, docking state and automatic removal
  of the player ship from active tactical space while docked.
- [ ] V1.3: persistent docked status and basic docked-services panel.
- [ ] V1.4: authenticated undocking/launch pose and temporary protection
  against immediate re-contact; server validates ship and bay occupancy.
- [ ] V1.5: actual credit-backed repair, shields, ammunition and trading
  through existing Ecto inventory/ship-condition transaction boundaries.
- [ ] Visually verify the real desktop client and paired-phone SBS graphics,
  alignment and scale at the docking mouth before activating docking.

### Pilot location continuity (2026-11-08)

- [x] Add PostgreSQL pilot checkpoints for SOL planet, voyage number,
  destination, mid-flight position, and interplanetary progress.
- [x] Persist the ship's authoritative local XYZ position and orientation on
  disconnect and every ten seconds while the game channel is connected.
- [x] Only restore an orbital pose when map ID, ship ID, voyage number and
  physical geometry all match. Ignore stale poses from earlier planetary visits;
  a new pilot still starts at Earth.
- [x] Rebuild SOL Navigation from the last versioned, validated checkpoint
  after OTP/server restart. Do not recreate stale NPC encounter leases.
- [ ] Run database migration and verify Venus reconnect, longer voyages,
  forced client termination and full Phoenix restart.
- [x] Extend checkpointing to manual deep-space regions and genuine empty-
  space waypoints, with the same map/ship/voyage checks and map bounds.
- [x] On logout, freeze the pilot's strategic cruise at the precise saved
  point; continue shared merchant traffic, then resume the player's voyage
  only after the next authenticated world join.
- [x] Invalidate old free-flight cockpit coordinates when automated cruise
  resumes so subsequent manual entries in the same voyage use fresh poses.
- [ ] Verify desktop manual free-flight logout/relogin and forced server
  restart in addition to the existing Venus reconnect regression.
- [ ] Persist shared merchant routes and base inventory separately.

### Green Starbase visual parity on paired SBS phone (2026-11-08)

- [x] Send only the canonical Green Starbase position/model and proximity
  flag to the read-only helmet navigation feed while at its SOL waypoint.
- [x] Track authenticated sector map ID from the headset's world snapshot so
  the existing stereo renderer can correctly show/hide deep-space objects.
- [x] Clear the station when departing; keep private contacts, cargo,
  pilot instructions and reputation out of the HMD rendering payload.
- [x] Add navigation-gating, payload and native stereo integration regressions.
- [ ] Live-test the Green Starbase from its exact Earth–Mars chart waypoint
  in both SBS eyes, including head tracking, approach and docking mouth.

### Phone SBS VR head-gaze prototype (2026-11-08)

- [x] Separate cockpit mesh/instruments from the camera. Ship orientation
  remains authoritative while device-orientation head rotation changes ONLY
  the Galaxy headset's local Three.js view.
- [x] Opt-in permission step and user recenter; gracefully retain normal SBS
  when motion sensors are absent, denied or unavailable over insecure HTTP.
  Camera sensor data never leaves the phone or issues flight input.
- [x] Add a physically ship-fixed NAV switch and read-only in-headset
  navigation display. Head gaze arms for 1.0 s, then fills a 0.8 s circular
  confirmation ring; looking away cancels, and holding never re-activates.
- [x] NAV, CLOSE and RECENTER are local headset controls only. Mouse steering,
  lasers, SOL course authority, docking and Phoenix channel contracts remain
  unchanged. No new assets, packages or database schema required.
- [x] Add optional trusted LAN HTTPS on port 4443 alongside the desktop
  loopback HTTP :4000, with strict exact-origin socket allowance. The HMD
  sensor requires a certificate valid for the laptop's LAN IP and trusted
  by the phone; no CA private keys or certificates are committed.
- [ ] Verify trusted HTTPS from Galaxy S21 on the local network, head sensor
  yaw/pitch/roll sign and neutral calibration. Untrusted HTTP origin typically
  blocks device-orientation permission in modern browsers.
- [ ] Verify both SBS eyes comfortably show reticle, NAV switch, countdown,
  and navigation panel without optical drift or cockpit/world camera clipping.
- [ ] Extend the same independent VR camera and gaze framework into ship and
  Green Starbase interiors after this prototype is validated.

### Earth respawn recovery: native verification (2026-11-08)

- [x] Authenticate respawn against a map-owned destroyed ship and restore its
  durable hull/shields, voyage and Earth position; reject client teleport requests.
- [x] Keep the death overlay included in installed Tauri markup and ensure it
  cannot be revealed during normal flight by Tailwind display precedence.
- [x] Add a whole-channel Venus-planet collision -> destroyed -> Earth reset ->
  fresh authenticated cockpit join -> flight-command acceptance regression.
- [ ] Run full ExUnit and JS/native test suites and manually playtest desktop
  destruction, respawn, Earth return and paired SBS viewer continuity.
- [ ] After live confirmation, proceed to Green Starbase Stage 6 services,
  beginning with repair pricing and credit-backed settlement.

### Green Starbase station attendants and dialogue V1 (2026-11-08)

- [x] Publish a server-owned fixed roster of six named kiosk contacts with
  room ID, job title and coordinates as compact world snapshot metadata.
- [x] Render low-poly attendant figures and in-world name/job labels in the
  shared desktop / paired SBS scene, without extra asset downloads.
- [x] Add a desktop-only E-to-talk prompt and keyboard-accessible response
  panel with distinct scripted topics for each role.
- [x] Validate docked session, matching room, physical range and permitted
  dialogue topic in MapServer on every dialogue request.
- [x] Repair contact reports live map-owned hull/shield values. No dialogue
  directly mutates money, cargo, equipment, missions or ship condition.
- [ ] Run Elixir, Phoenix and Node tests on the laptop and playtest all six
  kiosks, range/collision limits and HMD rendering.
- [ ] Wire real kiosk transactions, NPC schedules and larger dialogue trees
  in separate server-authorized milestones.

### Green Starbase rear airlock and station directory (2026-11-08)

- [x] Replace the formerly solid decorative hangar back wall with a real
  locally animated sliding door that opens as the pilot approaches.
- [x] Extend the MapServer-owned walking topology through a narrow airlock
  into a central concourse and six distinct walkable service rooms.
- [x] Build matching geometric walls, door apertures, raised signage, lit
  floors and counters for repair, trading, outfitting, resupply, missions
  and communications without downloading new assets.
- [x] Validate physically connected room transitions with bounded sweep
  collision, and persist room ID, walking position and heading using the
  existing authenticated location checkpoint and read-only SBS replication.
- [x] Show a compact station directory and live current-room label on the
  desktop; no fake purchase/repair/mission actions are enabled.
- [ ] On Pop!_OS: run tests, check passage through the small door, all six
  rooms, logout/reconnect from a service room, and verify phone SBS visuals.
- [ ] Add real NPC conversations and service transactions later, each with
  server-side permission and PostgreSQL consistency.

### Green Starbase authoritative station walking V1 (2026-11-08)

- [x] Add per-pilot server-owned station walking pose and bounded WASD,
  strafe/turn and mouse-look intents independent of the parked spacecraft.
- [x] Replicate the station avatar pose through existing world snapshots to
  desktop and read-only SBS; phone's local head tracking remains independent.
- [x] Restrict initial walking to the main hangar corridor with server bounds
  and a closed rear airlock. No client-driven teleport or alternate rooms.
- [x] Store the validated station-room position/facing in the existing
  PostgreSQL docked-ship checkpoint, tied to ship/map/voyage, without migration.
- [x] Restore the docked ship and avatar location after reconnect; checkpoint
  immediately on auto-dock, periodically and on clean logout.
- [ ] Run Elixir, Phoenix, JS/Tauri tests and perform real headset walking,
  reconnection, collision and launch checks.
- [ ] Add physical room transitions, detailed collision and real interactive
  services in separate milestones.

### Green Starbase automatic five-second docking (2026-11-08)

- [x] MapServer starts a server-owned five-second docking hold when the ship
  remains stopped inside the actual, collision-safe Green Starbase bay.
- [x] Cancel the hold if the ship moves, leaves the bay or loses its verified
  station eligibility; recheck SOL navigation authority before parking.
- [x] Automatically dock the existing player ship using the already-tested
  secured docking lifecycle, without any phone-originated controls.
- [x] Display the five-second countdown as a stereoscopic 3D HUD panel in
  both SBS eyes, plus a desktop countdown; no per-second socket spam.
- [x] Late-joining viewers resume the hold's remaining duration from the
  server's world snapshot; rejoining does not reset the hold on the server.
- [ ] Run core, channel and Node tests, then live-check stop, countdown,
  throttle-cancellation, automatic hangar transition and launch.

### Green Starbase immersive docked hangar V1 (2026-11-08)

- [x] The desktop 3D cockpit and paired read-only SBS headset now use a
  separate locally rendered industrial hangar interior while the existing
  MapServer world snapshot marks the authenticated pilot as docked.
- [x] Keep phone head tracking active through the same stereo camera while
  disabling invisible cockpit targeting and NAV gaze interactions in-station.
- [x] Restore the actual ship/cockpit scene on server-authorized launch,
  without copying the ship or changing flight, cargo, or persistent condition.
- [x] Replace the desktop's opaque fullscreen station panel with a compact
  corner services console so the new 3D space remains visible.
- [x] Preserve a docked pilot on reconnect from existing durable MapServer
  docking and world snapshots; keep the phone in its existing paired session.
- [ ] Live test approach / stop / dock / SBS view / reconnect / launch on Tauri
  and Galaxy S21 before adding repair charges and station commerce.
- [ ] Later: navigate through an interactive station interior, character
  movement, ship model at berth, signed economic transactions.

### Green Starbase Stage 4–7 — physical entry and launch (2026-11-08)

- [x] Allow docking only for a live authenticated pilot at the SOL Green
  Starbase waypoint, physically inside the central bay, stationary,
  with no active autopilot, throttle or laser engagement.
- [x] Park the exact existing ship inside MapServer's protected docked set,
  outside flight physics, targeting, collision and NPC combat. No ship cloning
  or combat repair occurs as a result of docking.
- [x] Preserve verified docked status in the pilot's existing PostgreSQL
  ship-pose checkpoint; a clean reconnect restores the parked state.
- [x] Simple docked interior panel and explicit server-issued launch command.
  Spawn the same ship outside the front entrance at a safe heading.
- [x] Reject forged or distant docking requests; no client-supplied position
  or station identity is used. No additional SQL migration is required.
- [ ] Stage 6 services: real repair prices, resupply, equipment, market, jobs.
  Current interior labels are disabled placeholders, not working services.
- [ ] Flight-test with the Tauri desktop client and paired SBS viewer.
  Verify approach, stop, dock, close client, reconnect, launch and inspect hull.

### Green Starbase Stage 3 — authoritative collision and proximity (2026-11-08)

- [x] Define the twin green pyramids, industrial struts, hangar frame, floor,
  and rear wall as swept collision solids in the server's physics coordinates.
  The central docking aperture remains OPEN: not a false solid sphere.
- [x] MapServer collision resolves both autopilot and manual thrust, stops
  unauthorized impacts outside the hull, and applies bounded impact damage
  without changing planetary refineries or planetary fatal impacts.
- [x] Activate the independent starbase's hull only when the authenticated
  pilot is stopped at the real SOL waypoint. Cache Navigation presence at
  one-second intervals rather than calling another GenServer every tick.
- [x] Distinct Green Starbase cautions, critical warnings, and the illuminated
  approach-lane label appear in the cockpit; docking is NOT yet authorized.
- [ ] Flight-test with 3D desktop and paired SBS: clear center approach,
  solid sidewalls, solid rear bulkhead, and remote deep-space inertness.
  Stage 4 adds docking clearance and a safe docked-state transition.

### SOL forward refinery collision safety V1.1 (2026-11-07)

- [x] Keep planetary fatal proximity independent from station approach telemetry;
  the Earth impact warning must never be mistaken for a refinery warning.
- [x] Derive an immutable 600-km station safety hull from each registered
  planet's server-owned orbital site. Sweep each player movement segment in
  true orbital XYZ coordinates, never against a projected Three.js mesh.
- [x] Resolve manual and autopilot station contact by stopping flight just
  outside the hull and applying bounded speed-dependent impact damage through
  the existing shield/hull combat rules. Destruction, if it happens, is a
  separate `:station_collision` cause rather than `:planetary_collision`.
- [x] Include independent caution/critical refinery warnings in authoritative
  snapshots and level-change events. Show a clearly labeled refinery warning
  in desktop/SBS cockpit and preserve world-state resynchronization behavior.
- [x] Add swept-contact, altitude-clearance, idle-tick, shield/hull,
  warning-transition, and map-server integration regression tests.
- [ ] Verify real laptop/SBS maneuvering against the **physical** station
  boundary. The long-range visual proxy may visually overlap the cockpit
  while the real station is still many kilometers away.
- [ ] Add explicit authenticated docking clearance, physical approach
  corridors, bay occupancy and speed gates before pilots can cross the
  protected hull boundary. The current sphere is a V1 safety approximation
  and does not authorize player docking.
- [ ] Spawn visible docked Scows at each numbered berth; reconcile their
  strategic cargo/occupancy with the same tactical physical identities.
- [ ] Later: tune collision volumes to the final mesh and hull scale, add
  repair/insurance/port fees, docking UI and proximity autopilot guidance.

### V1 ambient refinery drone logistics (2026-11-07)

- [x] Add **20 purely visual, non-targetable cargo drones** moving in four
  curved lanes between the planet-facing atmosphere and forward refinery.
  Two traffic lanes carry local resources inward and two carry processed
  supplies outward; phased repetition, subtle speeds and endpoint scale fades
  keep the streams continuous without creating world entities.
- [x] Draw using two reusable instanced low-poly meshes (cyan inbound and
  amber outbound). Reuse the camera-relative planet/refinery visual proxies
  so the streams appear connected in regular cockpit and SBS, without ever
  reinterpreting projected positions as physics or collision coordinates.
- [x] Render only while the current orbital planet and base match; hide
  automatically during SOL cruise, deep-space encounters and region changes.
  No Phoenix Channels, database records, cargo settlement, target selection,
  missile/laser hits, collision volumes, minimap objects or new assets.
- [x] Add deterministic path/phase, lifecycle, mismatch and visibility
  regression tests. Full in-game desktop and paired-phone SBS visual
  verification remains pending.
- [x] Validate the same four-lane stream geometry at 12 arrival bearings
  for each of Mercury–Pluto (including the dwarf planet). Add an atmosphere-
  tangent fallback for near-coincident display endpoints so a whole world's
  drone stream doesn't vanish at one approach angle.
- [x] Ensure every orbital refinery stays physically clear of its planet's
  fatal exclusion sphere; small planets such as Pluto use a minimum orbital
  spacing while retaining the same 600-km provisional station collision hull.
- [ ] Later: anchor streams to individually modeled berth pads and vary
  visual density from a single low-rate refinery activity indicator.

### SOL encounter overlap / mixed-faction guard (2026-11-05)

- [x] Keep one authentic pending/tactical encounter identity in every
  navigation snapshot while that pilot is fighting. Changing nearby traffic
  cannot replace the displayed combat vessel or faction mid-encounter.
- [x] Add a 15-second post-resolution clearance period to distinguish a new
  nearby ship's encounter from the just-finished fight. SOL traffic still moves
  and refineries still produce during this period.
- [x] Isolate tactical target locks and two-wing laser traces to the pilot's
  exclusively leased NPC. Another player's Scow or unrelated map NPC can no
  longer be struck by the same private encounter's weapon burst.
- [x] Reconcile faction offenses against both the SOL claim and the map's
  exact strategic contact/voyage identity. Seizure requires the verified
  tactical report's identity to match before any ledger credit.
- [x] Display the call sign and faction with each penalty and clear stale
  faction-hit banners when the tactical encounter changes.
- [x] Add regression tests for two overlapping Scows in one map and two
  distinct-faction merchants approaching the same pilot during one voyage.
- [ ] Run ExUnit/Node suites and live exercise on the developer workstation;
  code review is not a substitute for a passing test run.
- [ ] Longer term: separate physically shared multiplayer combat arenas from
  the current exclusive private tactical lease model, with explicit lawful
  collateral damage and faction-incident attribution.


### Scow defensive combat reliability (2026-11-06)

- [x] Reproduce the movement/range ordering defect through the complete
  MapServer combat path before changing production logic.
- [x] Preserve the AI decision-time firing origin through authoritative
  resolution so same-tick cruise/evasion cannot cancel a legitimate shot.
- [x] Keep neutral Scows passive until a confirmed hit and target only the
  pilot who owns the provoked tactical encounter.
- [x] Preserve the Scow's strategic identity, cargo settlement, faction,
  route heading and destination while it defends, evades or surrenders.
- [x] Prefer a collision-checked 340-unit Scow encounter separation and keep
  520-unit directional candidates as safe planetary/map fallbacks.
- [x] Cover defensive events/damage, cooldown, range rejection, movement,
  surrender/destruction and concurrent pilot isolation with deterministic
  full-MapServer tests.
- [x] Pass the focused NPC AI (4 tests), focused world/MapServer (45 tests),
  full umbrella (358 tests), and warnings-as-errors compilation checks.
- [ ] Resolve repository-wide Elixir 1.20 RC formatter drift before
  `mix precommit` can pass without unrelated formatting changes.
- [ ] Perform manual browser/SBS verification of neutral approach, defensive
  fire, evasion and surrender presentation.
- [ ] Replace private per-pilot tactical leases with a genuinely shared combat
  arena before introducing lawful collateral damage or cooperative defense.

## Unified GitHub Release Distribution — 2026-11-06

- [x] Release-manager source and workflows assembled on `sbs`; canonical version in root `mix.exs` (0.3.1), derived desktop build metadata and stable public filenames.
- [x] Ubuntu x86_64 OTP release build definition, migration entry point and CI startup smoke-test instructions.
- [x] Windows NSIS and Linux AppImage/`.deb` release staging, Tauri updater signatures, checksums and gated draft-first publication.
- [x] Release-specific offline version tests and push-time validation workflow.
- [ ] Inspect GitHub Actions validation results following merge/commit; resolve any CI build failures.
- [ ] Perform first signed end-to-end release test; GitHub Releases currently has no published package.
- [ ] Verify installer upgrades on real Windows/Linux systems and Android SBS phone pairing.
- [ ] Add separate EC2 deployment automation with backups, migrations and rollback controls.

See `docs/spacenova-release.md` for the distribution procedure.

### Release diagnostic packaging safeguard (2026-11-06)

- [x] Build local server diagnostics from temporary committed source rather than accidentally bundling workstation TLS keys.
- [ ] Run `./scripts/spacenova server` on Pop!_OS and verify a complete archive; isolated build may require additional disk space.

### Production Caddy compatibility (2026-11-06)

- [x] Align production runtime with observed working EC2 Caddy TLS on 443 and loopback-only Phoenix HTTP on 4000; preserve optional direct TLS.
- [x] Align Tauri default launcher URL with public HTTPS 443, migrate saved old production origin and revise tests/docs.
- [ ] Rebuild and stage server release from updated source; configure `SPACENOVA_PROXY_MODE=true` only in private EC2 systemd environment.
- [ ] Run production migration and controlled cutover after verifying database backup, then confirm public HTTPS and websocket operation.
- [ ] Publish/install new signed client version so existing Tauri installations adopt port 443 by default.

### Installed production client on HTTPS-inspected networks (2026-11-06)

- [x] Add opt-in native Tauri/WebKitGTK SOCKS5 handling for installed clients;
  public HTTPS certificate validation remains enforced.
- [x] Add one-command SSH tunnel + installed client runner and regression tests.
- [ ] Rebuild, reinstall and smoke-test the installed Linux production client
  through SSH with the current Fortinet-filtered network.

### Pilot registration verification recovery (2026-11-06)

- [x] 24-hour, SHA-256-digested, single-use email verification tokens.
- [x] CSRF-protected activation confirmation POST (safe GET for link scanners).
- [x] Non-enumerating resend form and per-account resend throttling.
- [x] Recovery path for failed initial email delivery without duplicating starter assets.
- [x] Domain/controller tests and separate registration CI workflow.
- [ ] Verify a production sending identity, configure Resend privately on EC2, and test real signup.
- [ ] Add durable mail outbox/automatic retries, per-IP abuse controls and password reset before public launch.

### Production email sending platform — 2026-11-06

- [x] Retain Swoosh as the mail API and add optional SMTP transport via gen_smtp.
- [x] Select Swoosh SMTP / Resend through a private environment setting, requiring TLS and provider credentials.
- [x] Separate working outbound transport from an explicit production registration open switch.
- [x] Add an operator-only probe to send a single test email without creating an account.
- [x] Document installation, private SMTP configuration, provider verification and a safe production test.
- [x] Resolve and commit gen_smtp / ranch Mix dependency lock entries.
- [ ] Validate production OTP release packaging and an actual SMTP delivery test.
- [ ] Verify SMTP sending identity, install private credentials, deliver an email to a real inbox.
- [ ] Open public registration only after real delivery succeeds and abuse controls are reviewed.


### SOL location-dependent space environments — Stage 1 (2026-11-20)

- [x] Define a single, server-owned visual-region catalog in compressed SOL game km:
  a broad asteroid belt (3D annular band), one fictional ion storm and
  a small Earth orbital-debris region. Deep space remains sparse.
- [x] Select the current environmental profile from the authoritative SOL
  ship position; belt intensity ramps in from its boundaries.
- [x] Replicate read-only region geometry and the selected profile through
  existing authenticated Navigation snapshots; the Atlas renders overlays
  without inventing destinations or changing navigation geometry.
- [x] Add pure classification boundary tests and Atlas rendering regressions.
- [ ] Run ExUnit and Node suites on the developer workstation (not run in
  this GitHub-only edit environment); manually inspect chart zoom and labels.
- [x] Stage 2: stable, deterministic nearby procedural scenery for ordinary
  and paired-phone 3D cockpit. Instanced meshes are visual-only, have no hitboxes,
  and use local-map/region-seeded cells so Atlas toggles cannot reshuffle them.
- [ ] Run the new Node field tests and visually verify desktop and SBS asteroid
  density, scale, sparse space and plasma colors on real devices.
- [ ] Stage 3: server-owned persistent physical hazards, legitimate collision
  geometry, salvage and damage; only after separate safety and persistence
  contracts have been tested.

- [x] Deliver the sanitized visual profile to the read-only paired helmet feed
  so both SBS eyes can render the same local environmental scenery.
- [x] Add regression tests for paired-device privacy and scene metadata; include
  environmental Core/Node tests and JS syntax checking in SOL free-flight CI.

### Pilot HMD smoothing/comfort fixes and predicted mouse look (2026-11-20)

- [x] Smooth headset entities between Phoenix/relay updates.
- [x] Single animation-frame request on the headset across sleep/wake.
- [x] `viewport-fit=cover` on `/helmet`.
- [x] Proximity warnings, encounter hold and surrender in the stereo HUD.
- [x] Pooled beam meshes; gap-aware SBS picking; parallel SBS eye axes;
  depth-correct sight ring; headset DPR cap 2.0; inward first-run gap.
- [x] Optional lens distortion pass (beta, off by default).
- [x] Laptop own-ship prediction between server ticks (mouse and keyboard).
- [ ] Run `mix test` / `mix precommit` (new controller test added).
- [ ] Manually verify on the S21 headset: full-width eye viewports, smooth
  motion on Phoenix and LAN relay, no frame-rate drop after sleep/wake,
  gaze cursor depth on NAV/HUD controls, HUD readability at DPR 2.0,
  distortion on/off.
- [ ] Browser-verify mouse-look feel on LAN and EC2.
- [ ] Calibrate lens distortion coefficients and per-headset FOV; consider
  storing them with the gap/IPD calibration.

### HMD head-tracking warning flash (2026-11-21)

- [x] Hold the last head pose while the sensor is quiet; neutral (not "lost")
  while a recenter waits for a fresh sample.
- [x] Show the cockpit warning only for denied / unsupported / HTTPS-required.
- [ ] Verify on the S21: hold still >2 s, tap-recenter, gaze RECENTER — no
  panel and no view snap.

### Green Starbase launch direction (2026-11-21)

- [x] Launch faces out of the bay; regression test flies 10 s at full
  throttle from launch without hull contact.
- [ ] `mix test` and an in-game launch check (laptop and headset).

### Manual laser aim (2026-11-21)

- [x] Wing lasers converge on the central sight (server-owned eye line).
- [ ] `mix test`; in-game check that a target in the sight ring is hit.
- [ ] Consider per-ship-class hit radii (Scow and freighters are larger
  than the 40-unit sphere).

### Story prologue: "First Run" (story-driven tutorial) — prologue playable server-side, not manually play-tested (2026-11-21)

Design: `docs/story-first-run.md`. An original SOL story whose prologue (a
first Helios courier run, Earth to Mars, interrupted by a raider attack on
Vesper-02) teaches flight, cargo, navigation, encounters, combat, surrender,
docking, station walking and mission completion. Branch `story_line`.

- [x] Story premise, cast, nine-step prologue with server triggers, failure
  rules and the Chapter 1 hook written down; Brad's decisions recorded.
- [x] Story progress store: `story_progress` (per pilot and chapter: step,
  flags, skipped, step timestamps) advanced only by server-confirmed events
  under a row lock; pure step engine `SpaceNova.Story.Prologue`.
- [x] Tutorial prompts and in-character comms lines: laptop cockpit card
  (`#story-comms`), one-line objective in the stereo HUD (laptop SBS and the
  paired phone headset via `helmet_story`), skip and resume.
- [x] Credits payout with a once-only receipt (`story_rewards`, unique per
  pilot and reward): 500 credits, Helios courier license flag, +5 Helios
  Courier Cooperative standing through the keyed faction-event ledger.
- [x] Staged encounters for one pilot: private Vesper-02 close pass (step 4)
  and a private, beatable Corsair-17 that surrenders at half hull (step 5).
  Neither enters shared traffic; live raider settings untouched.
- [x] Mara Venn, Juno Rook and Eno Kade story topics driven by story state;
  Mara's topic applies the scripted hull patch.
- [x] Mara's ai3d-generated 3D model plays its looping idle in the repair bay
  (client code and tests, 2026-11-23). The GLB file still has to be copied
  into `priv/static/images/game/station/`; not yet viewed in the cockpit or
  headset.
- [x] Combat balance for the first fight: player beam range 540 against
  NPC 420/380, so Corsair-17 is beaten by holding the range band
  (simulated; not flown).
- [ ] Manual play-through of all nine steps in the laptop cockpit and headset
  (not yet performed).
- [ ] Next milestone: Ilya Quill (Ship Outfitter) sells a small story-gated
  gear selection; first item still to choose.
- [ ] Open design questions: the leaker; confirm the one-time crate reissue
  at Earth (implemented provisionally to prevent a soft lock).



### Desktop HUD window customization

- Shared move, resize and reset controls for station, communications, inventory, story, network, tactical and Atlas panels; positions and sizes are stored locally per pilot. Existing cockpit lock and minimap controls remain unchanged; the unlocked ship status also gains width resizing. Station/dialogue delegated input remains intact.
- Added viewport clamping and preference validation tests. CI and manual desktop/Windows/SBS verification pending; no live deployment performed.


### Native gameplay browser guard

- Suppress WebView browser context menus and F5 / Ctrl+R / Cmd+R reload shortcuts during authenticated gameplay. Preserve custom Atlas menus, RMB firing, normal keyboard shortcuts, explicit logout and in-memory bearer credentials. Added native event regression tests; installed Linux and Windows WebView verification pending.


### Walkable ship interior during SOL cruise (desktop MVP)

- Optional first-person SpaceNova cabin with bridge, crew quarters and engineering during active uninterrupted autopilot transit. Local bounded walking pose; existing server cruise and station movement authority remain unchanged. Return to cockpit automatically on arrival, encounter, Atlas, loss of session or SBS/headset activation. RMB cannot interrupt cruise while walking. Procedural interior is provisional, not a ship-specific GLB or shared multiplayer interior; SBS walk presentation remains future work.
- Added movement/eligibility tests. CI and live transit verification pending; no release deployment performed.


### Native station GLB texture decoding

- Permit local blob URLs in native WebView image and fetch CSP directives for Three.js embedded GLB texture decoding. Script and object restrictions unchanged. Added CSP regression test and GLB metadata audit command (`node clients/tauri/scripts/audit-station-textures.mjs`). Actual installed model appearance and binary asset metadata still need verification; no model files changed.


### Juno Rook station character model

- `missions` now resolves to `juno_rook.glb` on the existing station character loader, with the ai3d source prompt committed as `examples/juno/prompt.txt` in the ai3d repository. Deliberately a text prompt, since no approved reference image exists for Juno; her slate-blue liaison uniform follows the attendant colour `0x8ca8dd` she replaces.
- [x] Client mapping, documentation and tests (`node --test js/game/*_test.mjs`, 595 pass).
- [x] GLB generated on the RTX 3060 rig and committed (1.90 MB, 15,460 triangles, `idle` clip, no compression; texture audit passes).
- [x] Reviewed in the native cockpit: correct model, facing visitors, server-owned interaction prompt intact.
- [x] Idle confirmed advancing in the cockpit; feet sit on the floor plane.
- [ ] SBS headset review (not yet performed).
- [ ] Optional reroll with a wider A-pose if automatic weights prove to bleed between arm and torso (X extent 0.90 against Mara's 1.94).


### Station attendant idle variation

- Per-attendant idle phase and playback rate, plus a shallow procedural arm swing over ai3d's generated idle, which animates only the spine and head. Runtime only: no asset, rig or network change.
- [x] Implementation and tests (`node --test js/game/*_test.mjs`, 604 pass).
- [x] Superseded for any character carrying a real idle: the swing only drives arms a clip leaves still, and a Mixamo idle moves them. It remains the fallback for characters still on ai3d's generated idle.
- [ ] Watch for forearm clipping on characters whose arms sit close to the torso (Juno's X extent is 0.90 against Mara's 1.94), which is where ai3d's automatic weights are most likely to bleed. Not seen in review so far.
- [x] Richer motion now comes from real clips, as expected: the Mixamo-named rig retargets without manual rigging.


### Station attendant gestures

- Gesture clips play as one-shots over the idle, scheduled per attendant. The runtime half is done and inert; the clips come from ai3d merging Mixamo animations onto the rig.
- [x] Runtime scheduler, crossfading and tests (`node --test js/game/*_test.mjs`, 614 pass).
- [x] ai3d merge stage, tested in real Blender (`bushman77/ai3d@52bdfd3`).
- [x] Mixamo clips merged into Juno Rook and reviewed in the native cockpit by the owner on 2026-11-28, reported as correct after four fixes in the merge: baked keys flipping hemisphere, imported source actions leaking into the GLB, the parent chain applied twice, and the clip's rest angles overriding the rig's own outside the arm chain. A combat idle mistaken for a neutral one accounted for a staggered stance and was replaced with Mixamo's Breathing Idle, which now supplies the idle in place of ai3d's generated one.
- [ ] Carry the same clips to Mara, Ilya, Tarek and Sera; only Juno has them.
- [ ] Review gesture frequency (currently every 14-30 s) and the 0.45 s ease; not yet judged against a real idle.
- [ ] Hand-detail gestures are unavailable: the rig ends at the hand with no finger bones, and the generated hands are fused. Whole-body gestures only.
- [ ] Not performed: SBS headset review of any gesture.
