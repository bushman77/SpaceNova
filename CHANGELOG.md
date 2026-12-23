## 2026-12-22 — Loading screen

The game shows the destination and current loading step during sign-in, sector changes, shuttle trips and respawns. The desktop client uses the existing title artwork. If a load fails or takes over 20 seconds, pilots can reconnect or return to the launcher.

All 132 focused Node tests passed, including coverage for the installed Gateway archive. Four simulated sign-in checks passed. Mix and live playtesting remain pending.

## 2026-12-22 — Indoor Gateway crew

Moved all four surface contacts inside their signed buildings. Updated objectives, headset placement and interaction ranges. The four entrances stay open. Existing pilot progress, the free shuttle and the installed world files are preserved.

All 127 focused client tests passed. Added server tests for door collision, blocked access and contact range. Mix and live desktop and SBS playthroughs remain pending.

## 2026-12-22 — Earth yard training

The Earth Shuttle Attendant can start Report to the Yard on the local playtest surface. The Yard Supervisor offers Tool Check and Anika Rao offers First Cut. Elias Mercer signs off on a new powered extraction. Each pilot can resume independently. The crew uses placeholder models and the return shuttle remains free.

All 78 focused client tests passed. Added server tests await Mix. The real-zone desktop and paired SBS playthrough is pending.

## 2026-12-19 — Earth arrival terrain textures

The grass and rock colour, normal and roughness maps now ship with the renderer. Local launches and release builds use the checked-in Poly Haven textures without running the downloader. The new regression test checks the six maps in the actual shipped module.

## 2026-12-18 — Category-based construction strip

The construction strip is rebuilt around categories rather than one flat list of 23 pieces. Z and C step between Foundations, Walls, Openings, Supports, Floors, Roofs, Access and Storage while the projector is equipped; tabs are also clickable. The wheel still runs through every piece in catalogue order and the active tab follows it, so a category is a shortcut rather than a wall.

The row now shows one category at a time, padded with empty slots to a fixed ten so the strip keeps a single width as you move between categories of different sizes. A larger name block sits at the left under its category, and a Required Materials panel sits at the right. When the purse is short the material line and the unaffordable icons are marked in red. That marking is advisory artwork only — the server still decides every build, as it did before.

Clicking an icon now selects that piece directly instead of stepping by an offset, which is what makes the padded rows and the tabs work; the arrows still step.

`pieceWindow` is gone, replaced by `groupRow` and `groupsOf`. Its coverage moved across: every design still has distinct artwork, every row holds exactly one selected piece, no row mixes categories, and a category smaller than the row is padded rather than wrapped into its neighbours. Client suite at 920 of 921, reproducing only the known published-asset failure.

Still outstanding from this milestone: right-click-and-hold to place, which replaces the current survey-then-confirm on LMB. That touches the placement input path rather than the strip and lands next.

## 2026-12-18 — Fix the renderer throwing on the storage crate

Adding the crate blueprint broke the construction strip. `granite_pieces.mjs` ends its shape switch in `default: throw Error("Invalid construction blueprint")`, and no `crate` case existed, so building the ghost or the placed mesh threw and the projector stopped responding.

The crate now renders as a banded stone chest — recessed body, overhanging lid and four corner posts — and has its own icon in the strip rather than falling through to the generic box.

This was caught by the client suite, not by me: `granite_pieces_test.mjs` already builds a mesh for every blueprint parsed straight out of the Elixir catalog, and both it and `construction_strip_test.mjs` assert the blueprint count. Adding a 23rd design without re-running the Node suite is what let the throw reach the client. Counts updated to 23 and distinct-artwork coverage now includes the crate. Full client suite back to 920 of 921, reproducing only the known published-asset failure.

## 2026-12-18 — Development boots without a headset certificate

Local development no longer stops when the headset TLS certificate is missing or no private LAN address can be found. The port 4443 listener is withheld and the reason is printed at boot; it is never downgraded to plain HTTP, so there is no insecure headset endpoint to fall into — there is simply no headset endpoint. Desktop play on port 4000 is untouched and now needs no certificate, no environment variables and no `CI=true`.

Previously `mix compile`, `mix phx.server` and the Tauri `predev` step all raised from `config/dev.exs`, because each one evaluates the dev config. Working around that with a command-line switch on every invocation was the wrong default for a machine that does not use the headset.

`:helmet_dev_lan_https_origin` is simply left unset when the listener is withheld. Its readers already default to an empty string and the existing CORS and helmet channel tests already cover the unset case, so pairing falls back to the behaviour it had before the origin existed.

Not yet verified: no Elixir in this workspace, so the rewritten config has not been evaluated. The source-level assertions in `helmet_https_config_test.exs` were checked by hand against the new text and all nine still match.

## 2026-12-18 — Base storage containers

The granite crate is now placeable and holds cargo. Building one mints a container identity server-side, never from client input, and provisions a `base` industrial inventory anchored to that identity in the same transaction as the piece, so a crate can never exist without somewhere to put things. Capacity comes from the blueprint at 500 kg and 500 litres.

A crate holding anything refuses demolition with `container_not_empty`. Refusing is the only rule that neither strands stacks at an unreachable anchor nor overflows the pilot's pack trying to hand them back. Claim removal already required every foundation to be gone first, and a crate keeps its supporting cell from being removed, so the ordering is safe without further work.

Access runs through `SpaceNova.World.ClaimAccess.tier/2`, which answers `:owner` or `:none` today. Storage admission and build permission are separate questions from the start, so the planned associate roster and guild grant widen one module rather than the construction and storage paths. `TerritorialClaim.visible/3` looks a claim up without filtering by owner precisely so standing is decided by that module and not by the lookup.

New channel events `claim_container_open` and `claim_container_transfer` check standing, storey and reach before moving a stack through the ordinary transfer path, which locks both storages and the account together.

Not yet verified: this workspace has no Elixir, so nothing here has been compiled or tested, and no automated coverage has been added for the new paths yet. The crate still has no client rendering, prompt or panel, so it cannot be used in the desktop client. Run `mix compile --warnings-as-errors` before anything else. No migration: `base` was already an accepted inventory kind.

## 2026-12-17 — Storage crate construction rules

Groundwork for base storage. A new `fixture` socket holds one piece per cell per storey, independently of floors, walls and roofs, so a crate can stand on a floor rather than replace it. `granite_crate` is a 1.2 m solid box costing six granite, carrying server-owned limits of 500 kg and 500 litres — five times a pilot's pack. It needs the foundation or reinforced deck beneath it, and may not take the console cell or a stair shaft.

Every container carries a server-minted identity stored in the claim's piece record. Loading refuses a container without one, and refuses an identity on a piece that is not a container, so a crate rebuilt on the same cell can never inherit the contents of the one demolished before it. Removing the support under a crate already fails the existing bottom-up validation. The per-claim record ceiling rose from seven sockets per cell to eight.

The crate is deliberately not placeable yet: nothing mints the identity, so placement is refused until the next commit adds storage provisioning and the access check. Do not look for it in the desktop client. Added Core unit coverage for placement, identity, both rejection paths and the console cell; the 11 Core tests pass. ExUnit for the server domain and `mix precommit` were not run here (no Elixir in this workspace). No migration.

## 2026-12-17 — Lossy demolition refunds

Demolishing a foundation or a construction piece now recovers three quarters of its granite cost, rounded down, with a floor of one block, so rebuilding a base is no longer free. Build costs are unchanged and the territorial claim device is still recovered whole. The projector's "Recover N granite" preview and the removal receipt both read the server's figure, so no client change was needed.

Added a Core unit test asserting the fraction and that no blueprint, at any storey, can be torn down for more granite than it consumed, and updated the construction ExUnit refund expectations. Elixir and Mix were unavailable in this workspace, so ExUnit and `mix precommit` were not run and remain pending. The client suite passed 920 of 921 Node tests, reproducing only the known published-asset failure. No migration; existing bases and saved pieces are unaffected. Desktop verification of the recovered amounts is pending.

## 2026-12-17 — Eight-storey construction

Construction now supports eight storeys. Reinforced decks and open stair flights get more expensive at each rise. The projector shows the current floor and cost. The HUD marks the first visit to the top deck in a session. Existing buildings remain on storey one.

New tests cover a seven-flight ascent and descent, saved elevation, unsupported pieces, the height cap, independent doors, material charges and refunds. All 35 focused Node tests and 13 surface gathering and construction ExUnit tests passed. Full runs passed 920 of 921 Node tests and 977 of 979 ExUnit tests. The unchanged branch reproduced the published asset, research eligibility and game content controller failures. Precommit compiled, then stopped on the same 107 files flagged by the baseline formatter. Live desktop and multiplayer checks are pending.

## 2026-12-17 — Larger territorial claims

- Expanded standard claims to 22 × 22 m with 121 foundation positions. The migration keeps existing structures in place and retains 10 × 10 m plots where expansion would conflict. The projector displays actual plot dimensions.
- All 132 available Node tests passed, including full-grid walking, corner snapping, retained limits and projector labels. Checked the migration selection query with ten synthetic SQLite cases. Added ExUnit coverage for expanded and retained plots. Mix was unavailable locally. ExUnit, live save migration and desktop playtesting remain pending.

## 2026-12-17 — Granite shelters

- Granite foundations and pieces now use textured stone and mortar. E or R3 operates owned doors. Roofs snap overhead and span supported rows. Switching away from the projector hides the boundary.
- All 129 available Node tests passed, including overhead snapping, door collision, targeting and boundary visibility. Inspected the generated stone texture. Added server coverage for span integrity and saved door state. Mix was unavailable locally. ExUnit and desktop playtesting remain pending. No new migration or zone assets required.

## 2026-12-17 — Construction piece selector

- The construction projector now shows a bottom row of selectable icons for all 20 masonry designs. Scroll to choose a piece, use Shift + wheel to rotate and Ctrl + wheel to adjust the first foundation. Claim rotation is unchanged.
- All 126 available Node tests passed. Added coverage for selection, icons, cost, delayed replies, wheel modifiers and cancellation. Reviewed the rendered SVG icons. Mix was unavailable locally and the full desktop layout and gameplay remain unverified. No migration or new zone assets required.

## 2026-12-17 — Granite cutter yield

- A large granite deposit now yields 12 granite per cut, up from two. Hand pickups still give one and iron deposits still give two. Existing receipts, energy costs and cooldowns are unchanged.
- All 122 available Node tests passed, including the harvest message and replay check. Updated ExUnit coverage for habitat yields, inventory settlement, retries and capacity rejection. Mix was unavailable locally. Live harvesting remains unverified. Restart the server to reload habitat quantities. No migration or zone rebuild is required.

## 2026-12-17 — Regional hillside claims

- Claims now use supported land across the 16 km Gateway region. The projector gives a direction out of settlement reserves and neighbouring plots. The console stays level on a footing across up to 1.25 m of relief. Tree clearing and recovery now reach regional cells.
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

## 2026-12-15 — GLB equipment binary chunk correction

- Correct the local candidate validator and fixtures to use the four-byte GLB BIN chunk type (`42 49 4E 00`), rather than three bytes. Document the test-environment diagnostic to avoid unrelated development HTTPS configuration. The user's real export passed manifest, byte count and hash checks before hitting the structural rejection. Regression check added; corrected real-asset verification remains pending.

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

- Mandatory exterior detail pass: one electrical control panel on each of the three facilities. Placement is derived from the authoritative commissioned walls, not fixed coordinates. Shuttle terminal on the north flank at X −55.00, Z −20.70 facing 180°, 5 units in from the pad-facing east corner so the public entrance face stays clear. Freight depot on the pad-facing loading wall at X 49.30, Z −26.00 facing −90°, clear of the sealed shutter whose half width is derived exactly as the facade pass derives it. Inspection office on the north flank at X 55.00, Z 19.30 facing 180°, 5 units in from the pad-facing west corner. All three are 1.685 x 1.400 x 3.631 units mounted at 2.60–6.23, identical in size, height and orientation treatment.
- No authoritative collision changed and no route narrowed. Depth is bounded by the 1.5 unit pilot radius the server already expands every wall by, so each panel occupies space the avatar cannot enter; the containment check is yaw-aware, which the depot's quarter-turned panel needs, and every footprint clears the band by 0.10 units. Mounting band clears the facade plinth at 0.1–1.9 and sits below the cladding. Width and height follow the source model's proportions from that fixed depth so the prop is never stretched.
- The prepared utility_box_01 GLB is now embedded in the asset pack alongside the material surfaces, cloned once per building with one shared geometry and material set disposed exactly once on scene exit. A pack without a model, or a model that fails to parse, still shows a panel per building built from simple geometry, so the requirement holds on a fresh checkout. Re-run `setup_earth_architecture_materials.py` to embed it; packs generated before this pass carry surfaces only.
- Executed: 746 JS tests pass (735 before, 11 added) and 36 Python tests pass, covering placement, entrance and shutter clearance, yaw-aware containment, proportion preservation, model validation, clone-and-dispose behaviour and the parse-failure fallback. One test-harness defect found and fixed along the way: a stub glTF parser answered every caller, so the vegetation renderer installed the panel model as its own LODs; production code shares `interior.parseGltf` correctly and was not at fault.
- Not executed: `mix format`, `mix precommit`, and any visual confirmation. Panel front-face orientation is the known unknown — the prop's forward axis was not observable here, so if the cabinet door faces into the wall the yaw needs a half turn. Browser, desktop and SBS appearance all still require owner review.

## 2026-12-05 — Realism pass 1: first visual review, decal palette corrected

- Owner's first screenshot of the textured pad. Confirmed working: the concrete pack loads and tiles at a believable slab scale with correct perspective falloff, the painted perimeter, guidance dashes and passenger safety band all read clearly, and no z-fighting, flicker or floating detail is visible. Measured from the capture, the lit pad is about RGB 71,70,62 against the old flat placeholder's 112,123,125, confirming the texture is applied rather than silently falling back.
- Defect found and fixed: the expansion joints rendered as pale blue-grey stripes. Their colour 0x4e5856 had been chosen to sit darker than the placeholder pad, but against the real paving it measures lighter and cooler, about RGB 85,95,91 over 71,70,62. The entire decal palette had been calibrated against the placeholder rather than the asset. Joints are now 0x2d2f2a and narrowed from 0.16 to 0.12, so they read as the widely spaced structural joints a real apron has instead of competing with the paving material's own much finer slab pattern. Added a regression asserting the joint is darker than both the lit paving and the untextured fallback, that every painted marking stays lighter than both, and that the joint is the darkest element on the pad.
- Executed: 734 JS tests and 36 Python tests pass. Still outstanding: `mix format`, `mix precommit`, SBS and low-power review, the designation marking and asphalt service lane which were outside the captured viewpoint, edge marker appearance at dusk or night if lighting varies, and measured frame time, draw calls and VRAM.

## 2026-12-05 — Realism pass 1: structure commissioning cleared, art verified against live geometry

- Owner ran the server diagnostics. Commissioning is healthy: all three candidates survey clean on the imported DEM (fingerprint adfd4aad..., relief 0.0 and grade 0.0 on 15/15/12 sampled vertices), `SurfaceStructures.preview/0` returns all three buildings, and `SurfaceStructureLayout.current/0` reports 3. Both failure modes identified by static inspection are therefore ruled out for this terrain: the environment gate is satisfied and the exact-zero relief clause is not firing. The brief's instruction to diagnose an Earth structure visibility issue appears stale relative to the settlement doc's own later history, which records the buildings rendering through the scale correction, exterior pass and depot shutter. No server change was needed and none was made; the exact-zero relief clause remains brittle against a different DEM but is explicitly not the current problem.
- Transcribed the live commissioned geometry into a regression fixture and verified the decoration derives from it rather than from assumptions: all 19 boxes pass the client validator unchanged and match Core's own expected count; approach paving is produced for the terminal at x -50..-42 z -2.8..2.8 and the office at x 42..50 z 32.2..37.8; the closed depot receives only the restricted apron and hazard markings and never a walkway; and both on-pad guidance runs terminate inside the pad edge with the paving starting at exactly x +/-42, leaving no gap or overlap. Earlier hand-written test fixtures proved to match the real geometry exactly.
- Executed: 734 JS tests pass (729 before, 5 added) and 36 Python tests pass. Outstanding and now the sole blocker: `mix format`, `mix precommit`, and actual visual acceptance in browser, desktop and SBS with before/after screenshots and measured performance. Nothing is yet known about appearance.

## 2026-12-05 — Realism pass 1: pipeline verified end to end on real assets

- Owner ran the corrected pipeline to completion on Blender 4.1.1. All four archives inspect, classify and convert; the manifest validates; the client module is generated; and `mix assets.build` plus the native and SBS bundles rebuild. Measured 1K output at quality 92 base colour and 95 linear: concrete_pavement 3 maps / 992,308 bytes, asphalt_floor 3 maps / 1,311,629 bytes, corrugated_iron 4 maps / 737,418 bytes, utility_box_01 4,404 triangles / 750,484 byte GLB. Embedded 3 surfaces totalling 3,041,355 bytes of maps; the utility box is prepared but not embedded since only material surfaces enter the module. Bundle effect measured at about +3.9 MB each: app.js 29.9 to 33.8 MB, native_game.js 29.6 to 33.5 MB, helmet_gateway.js 29.1 to 33.0 MB, consistent with base64 overhead; esbuild's size warning predates this pass. Levers if that needs trimming are `--jpeg-quality`, `--data-quality` and `--resolution 512`, with 4K sources still cached.
- Corrected an earlier inaccuracy in the asset documentation: **none** of the four archives ships an ambient occlusion map, not only concrete_pavement, which is why AO is optional. Only corrugated_iron and utility_box_01 ship metalness. Every source map is 4096 x 4096, with normal, roughness and metalness as float EXR. No DirectX normal was encountered and displacement was set aside in every case.
- Inspection report polish prompted by the run: reading colour space on Blender's internal Render Result and Viewer Node datablocks logged a bpy.rna enum warning, now guarded, and `missing_textures` entries carry their role and a note so the preview scene's `graffiti_shelter_1k.hdr`, referenced by two blends but absent from the archives, is no longer indistinguishable from a genuinely missing material map.
- Executed: 729 JS tests and 36 Python tests pass. Still outstanding and the only thing now blocking the milestone: `mix format`, `mix precommit`, server commissioning with both flags, and actual visual review in browser, desktop and SBS with before/after screenshots and measured performance. Nothing is yet known about how the pad looks. Specific risks to examine are banding on the normal and roughness maps from writing linear data through JPEG, tiling scale at eye height and distance, designation legibility, and z-fighting where decal bands meet at grazing angles.

## 2026-12-05 — Realism pass 1 fixes from the first owner run

- Owner ran the pipeline on the real archives with Blender 4.1.1 and hit two defects, both now fixed. The inspection driver passed the report path to `blender_inspect_architecture.py` positionally while that script declares `--output`, so argparse exited 2 before any inspection ran; the command is now built by a tested `inspect_command/3`, and a contract test parses each driver's actual arguments with the Blender script's own parser, which is the check that was missing. Preparation then converted all four archives successfully but the manifest rejected the output: writing float EXR normals as PNG produced 16-bit maps of 5.5-6.0 MiB each, and letting the glTF exporter keep PNG sources as PNG produced a 6.3 MiB utility box.
- Every map is now JPEG with output pinned to 8 bits per channel, matching what the existing terrain pack already ships for its own nor_gl maps, with linear maps written at a higher default quality than base colour via a new `--data-quality`. Model sources are scaled so the GLB embeds game-sized textures but their maps are no longer written out separately, since they ship inside the model, and embedded images are forced to JPEG. Site-prop budget raised to 3 MiB; the per-map allowance is 3 MiB at 1K and now scales with area so a deliberate 2K run is not rejected as implausible, leaving the 24 MiB pack budget as the real guard. Budget rejections now name the allowance instead of calling a size implausible.
- Observed source contents recorded: `concrete_pavement` ships no ambient occlusion map, which is why AO is optional; `corrugated_iron` adds metalness; displacement was set aside in every case and no DirectX normal was encountered. Draco is available in that Blender build and stayed off as intended.
- Executed: 729 JS tests pass and 36 Python tests pass, including new regressions for the argument contract, the JPEG map format, the resolution-scaled allowance and the real observed byte sizes. Still pending on the owner's machine: a clean end-to-end run producing the embedded module, `mix format`, `mix precommit`, server commissioning, real browser/desktop/SBS rendering and measured performance. JPEG quality on the linear maps and colour-space correctness on write are the specific new risks to look at during visual review.

## 2026-12-05 — Continental Gateway realism pass 1: asset pipeline and landing pad

- First art slice of the owner-approved realism pass, on `bushman77/continental-gateway-art-pass`. Added a reusable architectural asset pipeline modelled on the existing Earth tree scripts: inspect, prepare and setup drivers plus two Blender background scripts, reading only the four supported local Poly Haven archives (`concrete_pavement`, `asphalt_floor`, `corrugated_iron`, `utility_box_01`) from a configurable source directory defaulting to `~/Downloads`. Archives are read-only and extracted once into a SHA-256 addressed cache through the existing unsafe-member guard; layout is observed rather than assumed. Conversion runs with `--factory-startup --disable-autoexec`, writes 1K square maps (configurable 512/1k/2k) retaining the 4K sources in cache, keeps base colour sRGB JPEG and normal/roughness/AO/metalness linear `Non-Color` with lossless PNG normals, requires OpenGL normals, rejects DirectX normals, and sets aside displacement and packed ARM. Manifest records source page, archive and output SHA-256, byte sizes, pixel dimensions read back from the written file headers, formats, colour spaces, triangle count and exact conversion settings; GLB reuses the shared no-decoder-extension rules under a 6000 triangle and 2 MiB site-prop budget. Offline `--check` verifies a prepared pack with no Blender, archives or network, and reports missing or corrupt assets honestly. Processed maps embed as base64 into `earth_architecture_data.mjs`, which the existing esbuild tasks already compile into the Phoenix, Tauri and SBS bundles; no new asset path, no runtime Poly Haven or CDN dependency, and neither archives, 4K sources nor payload are committed. The checked-in module stays null, preserving flat fallbacks.
- Landing pad: replaced the plain gray pad material and four hardcoded marking boxes with a deterministic pure-function decal plan — 12 m slab seams, restrained painted perimeter, directional guidance to both public building approaches, passenger safety markings around the return terminal canopy, painted settlement designation, asphalt freight service lane meeting the existing restricted apron, and low-profile edge markers. Each role occupies its own vertical band so no coplanar decals share a top plane; maximum relief 0.19 units, well under a step. Preserved the 84 × 84 footprint, 0.12 slab thickness, authoritative terrain elevation, server descriptors, doors, furniture, shuttle interaction area and clear return route. No collision shape, route permission, terrain edit, avatar rescale, NPC, mission or solid prop introduced. One shared texture set tiles by world-scaled geometry UVs instead of per-mesh texture copies; repeated dressing instances down to 18 draw calls from 70 decals; low power keeps the same layout with thinner dressing. Existing site paving and restricted apron now resolve to the same concrete and asphalt surfaces. Per-surface non-fatal fallback: a surface is promoted only once its own base colour decodes, otherwise the previous flat colour and all geometry remain.
- Executed: 729 JS tests pass (705 before, 24 added) and 29 new Python pipeline tests pass; extraction, cache addressing, role classification and the full offline check and embed path were exercised on synthetic fixture archives and a fixture pack. Pre-existing unrelated failure left untouched: `test_crown_gets_most_of_available_budget` asserts 3850 against the documented actual 3849 retained twig triangles.
- Not executed and required from the owner: Blender conversion of the real archives, `mix format`, `mix precommit`, `mix assets.build`, the Phoenix server with `SPACENOVA_SCRIPTED_QUESTS=1` and `SPACENOVA_EARTH_STRUCTURES=1`, actual browser/desktop/SBS rendering, before/after screenshots and measured frame time, draw calls, triangles and VRAM. No Blender or Elixir toolchain and no source archives were available in the editing environment, so no texture was converted and no rendering or performance claim is made. Structure commissioning was inspected statically only; see the realism pass notes for the exact failure chain to check first. Corrugated iron and the utility box are prepared but deliberately unplaced, pending owner visual review of the pad.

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

## 2026-12-03 — Planetary transit design

- Added [PLANETARY_TRANSIT.md](docs/story/PLANETARY_TRANSIT.md) revision 0.1: forward mining base passenger taxis, physical body restrictions, durable pilot location separate from ship berth, recovery and return transit, preserved fatal personal-ship collisions and staged Mercury vertical slice.
- Documentation only. No docking, collision or gameplay changes, new tests, migrations or deployment. Fare, terminal/site placement and subsequent body routes remain proposed; Mix unavailable, no runtime verification performed.

## 2026-12-03 — Research and technology design

- Added [RESEARCH_AND_TECHNOLOGY.md](docs/story/RESEARCH_AND_TECHNOLOGY.md) revision 0.1: evidence-led research progression, technology dependencies, independent research/fabrication/operation rights, planetary landing and construction constraints, facility capabilities, declarative authoring, persistent settlement and staged surface/base integration.
- Design-only milestone on quest_engine. No implemented gameplay, new tests, migrations or deployment. Existing lore and campaign order unchanged; balance, licensing, first landing region and implementation order beyond existing gates remain subject to review. No runtime tests or manual verification performed; Mix unavailable in editing environment.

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

## 2026-12-01 — Mercurial Forward Base is dockable

- The Mercurial Forward Base accepts pilots. Fly up to the refinery, come to a stop against its hull, and the same five-second automatic hold that berths you at Green Starbase berths you there. Moving off, throttling up, plotting a course or engaging a target cancels it, exactly as before.
- Station identity is now a first-class server concept (`sol:starbase:green`, `sol:base:mercury`). The berth, the saved pose, the interior roster, the HUD labels and the campaign's docking objectives are all keyed by it, so two stations can never be confused for one another. Green Starbase records saved before this change carry no identifier and are read as Green Starbase, which is the only station that could have written them.
- The station hull is still a protected solid. Docking adds a 120 km berth envelope *outside* the existing 600 km collision sphere and nothing else: the swept-hull test runs first, so arriving fast still costs you the impact and its speed-dependent damage, and you can only start the hold after that impact has brought you to rest. Nothing about the forward base collision system was disabled, and the other eight planetary refineries remain non-dockable.
- Parking normalizes the pose to 20 km of clearance on the bearing you flew in on, rather than leaving the ship resting on the collision boundary. That matters beyond tidiness: the persistence layer refuses to save any planetary pose it reads as inside a station hull, and a berth sitting exactly on the boundary has zero clearance, so it would have been silently dropped on logout. Launch releases 800 km out, radially outward from Mercury through the station and facing away — outside the hull, outside the berth envelope so an idle pilot is not immediately re-docked, and clear of the planet's lethal exclusion sphere. The outward bearing is deliberately not the pilot's arrival bearing: the station orbits only 3,708 km from Mercury's centre against a 2,635 km exclusion radius, so releasing a pilot who moored on the planet-facing side along their own approach would have launched them into the planet.
- The interior is Green Starbase geometry for now, with Mercurial Forward Base identity. It is walkable, and it has no crew: attendants, dialogue, purchases, refits and the prologue's hull-patch bench are all refused at a forward base rather than quietly duplicated there. The docked panel hides the station directory and says so.
- Shared interior presence is scoped by station instead of by private flight map. Pilots berthed at Mercury see each other even though Green Starbase exists separately inside each pilot's own deep-space region, and a Green Starbase pilot never appears inside Mercury.
- Campaign docking objectives are gated to Green Starbase on both paths that can satisfy them — the live dock event and the offline-dock reconciliation at join — so a Mercury berth cannot advance the prologue by accident. No story content, reward receipt or progress row changed.
- Umbrella `mix test` on this branch: `apps/core` 374 (42 added), `apps/spacenova` 110, `apps/spacenova_web` 120, 0 failures, all three apps compiling cleanly with no new warnings. `node --test js/game/*_test.mjs`: 621 pass, 0 fail (7 added). The core and JS suites also ran in the editing environment; that environment cannot build the other two apps at all, since hex.pm is unreachable there, so this was the first compile of `pilot_location.ex`, `spacenova/world.ex`, `station_pilots.ex` and `world_channel.ex`.
- Worth stating precisely, because an earlier run misled us: a local run reporting the same 110 and 120 had been made on a checkout *without* this milestone, which showed up as `apps/core` reading its pre-change 332. This milestone adds no Elixir test to either app, so those two totals are identical with or without it. What they establish is compilation and the absence of regression in berth persistence, the reconnect path, station-scoped presence and the story gating — not coverage of the new station-identity behaviour, which is tested in `apps/core`.
- Not run as a unit: `mix precommit`. Its `format --check-formatted` step cannot pass repo-wide, because under the CI-pinned Elixir 1.18.4, 84 of 113 `apps/core` files were already unformatted before this change. The five new files are formatted and no pre-existing file was reformatted, so that gate is unchanged rather than fixed; clearing it is a separate commit.
- Not performed: any manual verification. No in-cockpit approach, dock, walk, launch or reconnect at Mercury; no two-pilot interior observation; no SBS headset view; no re-run of the Green Starbase playthrough. Launch geometry is the piece to watch in the cockpit: the release bearing is radially outward from the planet, and if it were wrong the pilot would be put inside Mercury's exclusion sphere, which is fatal rather than cosmetic. No release or deployment.

## 2026-11-29 — Juno Rook gestures confirmed in the cockpit

- Owner reviewed Juno in the native cockpit and reported the animation correct. No client change: this entry records the verification and the ai3d fixes it took, so the roadmap no longer claims the review is outstanding.
- Four defects in ai3d's gesture merge were found through cockpit review rather than by its tests, each one masking the next: baked quaternion keys flipping hemisphere (one frame spun the bone 359.9 degrees and tore the mesh), the FBX importer's own actions leaking into the GLB as clips driving a skeleton the rig does not have (which froze the attendant in its bind pose), the parent chain applied a second time to every child (35 degrees of error at the upper arm, 79 at the forearm), and the clip's rest angles overriding the rig's own outside the arm chain (shoulders slung low). All four now have regression tests that fail without their fix.
- A clip chosen by name turned out to be a combat idle from a weapons pack, which accounted for a staggered, weight-forward stance read as "funny looking". Replaced with Mixamo's Breathing Idle, which ai3d now uses in place of its generated idle when supplied as `gestures/idle.fbx`.
- Still outstanding: the other four attendants have no gesture clips, the 14-30 s interval and 0.45 s ease have not been judged against a real idle, and no gesture has been reviewed in the SBS headset.

## 2026-11-28 — Ignore gesture clips that drive no bone

- A clip authored for another skeleton still has tracks and a duration, so it schedules and plays normally while moving nothing, leaving the attendant frozen in its bind pose for the clip's length. ai3d was leaking the raw imported Mixamo actions into the GLB (`Armature.001|mixamo.com|Layer0`), which is fixed at source in `bushman77/ai3d@1ec1e42`, but the client no longer depends on that: a gesture clip is only scheduled if at least one of its tracks targets a bone this model has. The count set aside is exposed as `skipped` for diagnosis.
- `node --test js/game/*_test.mjs`: 614 pass, 0 fail (3 added, covering foreign-clip detection, foreign clips never being scheduled, and an attendant whose only extra clips are foreign still running its idle). Not run: Mix/precommit, no Elixir runtime in this environment. Not performed: in-cockpit confirmation, which needs a regenerated GLB.

## 2026-11-28 — SBS token comparison maintenance

- Replaced the deprecated ring comparison API in both invitation and session token verification with subtle::ConstantTimeEq; retained ring secure randomness and the existing token lifetime, single-use and TLS checks. Promoted the already locked subtle 2.6.1 to a direct dependency, without updating other Cargo packages.
- Added token comparison regression coverage (matching, mismatched, truncated and extended tokens). Cargo/Mix unavailable in editing environment; locked build, Rust tests, Mix precommit and manual SBS pairing remain pending. No release or deployment.

## 2026-11-27 — Station attendant gestures

- Any clip in a station GLB that is not the idle and not ai3d's `ai3d_pose_test` is now treated as a gesture: a one-shot performed over the idle every 14-30 seconds, weighted in and out on a smoothstep so it never pops, with the idle still playing underneath so the attendant never snaps to a different base pose. Timing is seeded from the attendant's contact key, so two attendants in a room do not gesture together and the same pilot sees the same behaviour on every visit.
- The procedural arm swing yields while a gesture runs, since a real clip owns the arm, and resumes afterwards.
- Entirely inert until clips exist. None of the five current models carry a gesture clip, so this release changes nothing visible; `splitAnimationClips` returns an empty gesture list and the animator behaves exactly as before. Producing clips is an ai3d change (`bushman77/ai3d@72f81b3`), which merges Mixamo `.fbx` files onto the Mixamo-named skeleton.
- `node --test js/game/*_test.mjs`: 611 pass, 0 fail (7 added, covering clip splitting, gesture weighting, the schedule being deterministic per attendant, the swing yielding and resuming, and no-gesture rigs being unaffected). Not run: Mix/precommit, no Elixir runtime in this environment. Not performed: any in-cockpit observation, which cannot happen until gesture clips are generated.

## 2026-11-27 — Station attendant idle variation

- Attendants no longer share one synchronized loop. Each derives a stable phase from its contact key, so it enters the idle at its own point and runs between 0.92x and 1.08x speed; two attendants in frame never breathe in step, and the same pilot sees the same station on every visit.
- ai3d's generated idle rotates only Hips, Spine1, Spine2, Neck and Head. The arms carry two identical keyframes and never move, which is what reads as stiff. Added a shallow procedural pendulum (0.045 rad, ~2.6 degrees, offset per side) on the upper arms, applied after the mixer and composed from the pose the clip settled on, so it cannot accumulate. Presentation only; nothing is networked and no asset changed.
- The swing axis is derived from the limb's rest direction rather than assumed, so it stays correct regardless of the exporter's axis convention. An arm a clip genuinely animates is skipped and left to the clip, so this does not fight future Mixamo-sourced animation.
- Two defects found by the new tests and fixed before merge. Bones were matched as `mixamorig:LeftArm`, but THREE's PropertyBinding strips `:` and GLTFLoader sanitizes on load, so the real bone is `mixamorigLeftArm` and the lookup would have silently matched nothing; matching is now on a normalized name and both spellings are covered. Separately, THREE's PropertyMixer skips writing a value that has not changed, so the constant arm tracks are not rewritten per frame and multiplying onto the mixer output wound the arm around; verified against `juno_rook.glb` that all four arm tracks are constant.
- `node --test js/game/*_test.mjs`: 604 pass, 0 fail (9 added). Not run: Mix/precommit, no Elixir runtime in this environment. Not performed: in-cockpit or headset observation of the new motion, which is the only way to judge amplitude and whether weight bleed causes forearm clipping on the narrower characters.

## 2026-11-27 — Juno Rook model installed and verified

- `juno_rook.glb` is committed (1.90 MB, 15,460 triangles, 25 joints from `mixamorig:Hips`, `idle` plus the ignored `ai3d_pose_test`, three embedded JPEG textures, no Draco or meshopt). Bounds are feet-at-zero and 1.99 high, matching Mara, Ilya, Sera and Tarek, so the runtime's rescale to 8.5 station units needs no per-character adjustment. `node clients/tauri/scripts/audit-station-textures.mjs` passes for all five models.
- Owner confirmed her in the native cockpit: correct model, facing the visitor without extra yaw, and the server-owned `E` prompt still naming Juno Rook, Mission Liaison. Not verified: the idle loop actually advancing, foot contact at the floor plane (both outside the observed frame), and the SBS headset view.
- Known deviation, no action taken: her X extent is 0.90 against Mara's 1.94, so the shape stage pulled her arms closer to the torso than the prompt's A-pose specifies. Height-based scaling makes this cosmetic, but it is the condition under which automatic weights bleed between arm and torso; watch for forearm clipping during the idle.
- Corrected the ai3d install path in this repository and in ai3d: the checkout is `~/SpaceNova`, not the pre-rename `~/darkorbit_umbrella`. Against a missing path ai3d skips the copy rather than failing, which silently leaves the GLB in `outputs/`.
- Not run: Mix/precommit, no Elixir runtime in this environment. Not addressed: the orphaned 17.6 MB `mara_venn-1f0eea...glb` digest staged into every native build.

## 2026-11-27 — Juno Rook station character model

- Mapped the `missions` attendant to `juno_rook.glb` in `station_character_models.mjs`, so Juno Rook's Mission Office figure is replaced by an imported model on the same loader path as Mara, Tarek, Sera and Ilya. Presentation only: identity, role, room, position, dialogue and story offers still come from `Core.World.StationAttendants` through MapServer, and no reward, progress or roster behaviour changed.
- The GLB itself is not committed. Until it is generated it is a missing asset, which the loader already handles by logging once and keeping the procedural figure, so Juno looks exactly as before on a checkout without the file. Her source prompt lives in ai3d as `examples/juno/prompt.txt` (text prompt; no approved reference image exists for her) and installs with `make_character.sh --install-as juno_rook`.
- Reworked the two asset-map tests that used `missions` as the example of an attendant with no configured model to use `comms` (Eno Kade), and extended the per-attendant test to five configured models. Ran `node --test js/game/*_test.mjs`: 595 pass, 0 fail. Not run: Mix/precommit (no Elixir runtime in this environment). Not performed: any native cockpit or headset view of Juno, which cannot happen until the GLB exists.

## 2026-11-27 — Completed chapter dialogue

- Juno's greeting and contracts response now acknowledge completed Leaked Routes and the VX-204 lead without opening Chapter 2 or repeating payment. Stage 4 retains its contextual message. Added pure dialogue and no-repeat regression assertions; local tests pending.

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

## 2026-11-24 — SBS cockpit

Removed the top-right RX/TX bandwidth card from both headset eyes and its once-per-second refresh. The headset still collects network estimates for console inspection.

## 2026-11-21 — SpaceNova namespace migration

- Renamed application/module references, directories, CI paths, and configuration.
- Automated tests have not yet been run; local verification is required.
- Existing database data and production deployment need separate migration checks.

# Changelog

## Unreleased

### Imported models for every station attendant; Ilya Quill slot (2026-11-23, branch `story_line`)

#### Changed

- `GreenStarbaseInterior` loads an imported GLB for **every** attendant listed
  in `STATION_CHARACTER_ASSETS` (keyed by `Core.World.StationAttendants`
  id), not only Mara. Each gets the same placement, idle animation and
  fallback; one request per attendant per station scene.
- Added `outfitting: /images/game/station/ilya_quill.glb` (Ilya Quill). Until
  that file exists Ilya keeps his procedural figure (one console info line).

#### Tests

- `station_character_models_test.mjs`: two attendants with assets load their
  models, one without keeps its figure, no repeated requests.
  `npm test` in `apps/spacenova_web/assets`: 528 passed, 0 failed.
- **Not run:** `mix precommit` (JavaScript-only). **Manual verification not
  performed** (Ilya's model has not been generated yet).

### Mara Venn's 3D model plays an idle animation (2026-11-23, branch `story_line`)

#### Added

- The Green Starbase repair bay plays the imported character's **idle**
  animation (`createCharacterAnimator` in `station_character_models.mjs`,
  driven by the interior's existing frame delta). Clip choice: `idle`, then
  any clip with "idle" in its name, then any clip except ai3d's report-only
  `ai3d_pose_test`; a GLB without clips simply stands still, as before.
  Skinned meshes are exempt from frustum culling (rest-pose bounds do not
  cover animated poses). The mixer is stopped and uncached on dispose.
- Mara's GLB comes from the ai3d pipeline (github.com/bushman77/ai3d):
  single closed mesh, Mixamo bone names (`mixamorig:*`), automatic weights,
  8 s looping `idle` clip (arms relaxed, breathing, slow look-around).
  Placement, scaling and the existing fallback are unchanged.

#### Tests

- `station_character_models_test.mjs`: idle clip selection (never the pose
  test), looping and culling on a skinned fixture, and the Green Starbase
  interior advancing and disposing the animation. `npm test` in
  `apps/spacenova_web/assets`: 527 passed, 0 failed. `npm test` in
  `clients/tauri`: 43 passed, 0 failed.
- **Not run here:** `mix precommit` (JavaScript-only change; no Elixir files
  touched).
- **Manual verification not yet performed:** viewing the animated model in
  the laptop cockpit and the paired SBS headset. The GLB itself is not in
  this commit; copy it as described in
  `apps/spacenova_web/priv/static/images/game/station/README.md`.

### Trade Exchange: sell looted cargo, buy common goods (2026-11-23, branch `story_line`)

#### Added

- Tarek Sol's Trade Exchange is live (`SpaceNova.Trade`,
  `SpaceNova.Trade.Market`). Pilots sell any cargo in their hold and buy
  stocked common goods at fixed, tight prices (sell 75 / 200 / 450 credits
  per tonne by tier; buy at sell x 1.3, so same-desk arbitrage always
  loses). See `docs/green-starbase-trade-exchange.md`.
- Tarek's dialogue gains **Open trade console**; a new console
  (`station_trade_panel.mjs`, `#station-trade-panel`) lists the cargo board,
  hold usage and credits, with a tonnes picker and Sell / Buy buttons.
- Channel events `station_trade`, `station_trade_sell`, `station_trade_buy`
  (cargo id + whole amount 1-1,000 only; anything else is `invalid_trade`).
- `Core.World.station_purchase/3` and `MapServer.station_purchase` take the
  kiosk to check (`attendant:` option, default `"outfitting"`), so trades are
  proven to happen at Tarek's kiosk.

#### Changed

- Station help text and Tarek's "market"/"prices" lines no longer say cargo
  trading is offline.

#### Fixed (CI: "Verify SOL free-flight mechanics", red since at least 2026-11-22)

- `helmet_channel_test.exs` still expected `solar_accept_surrender` from the
  headset to be refused as read-only, but the 2026-11-21 gaze surrender
  feature deliberately allows it (payload ignored, resolved from the
  pilot's own session). The test now asserts that behaviour for both
  `solar_accept_surrender` and `solar_seize_cargo`. That stale assertion
  skipped the test's cleanup, so `HelmetManager` crashed on teardown and the
  next test's join failed ("join crashed"); the first test now also waits
  for its channel to close before the sandbox is released.
- `MapServer.available?/2` reported a map that had just stopped as available,
  because `Registry` drops entries asynchronously after the process exits
  (about 22% of the time in a 2,000-run standalone reproduction). It now also
  checks that the registered process is alive. This fixes the flaky
  `world_test.exs` free-flight assertion and a real window in which
  `FreeFlightRegion.ensure_started/2` could skip restarting a pilot's map.

#### Tests

- Added `apps/spacenova/test/spacenova/trade_test.exs` (price book, sell, buy,
  refusals leave credits and cargo unchanged, no same-desk arbitrage, input
  validation, snapshot); a kiosk check in
  `green_starbase_docking_integration_test.exs`; channel refusals in
  `world_channel_test.exs`; `station_trade_panel_test.mjs`.
- **Not run here:** `mix test` / `mix precommit`. The session's network
  policy blocked the Hex package registry (`repo.hex.pm`), so project
  dependencies could not be fetched. Instead: every changed Elixir file was
  parsed with Elixir 1.18.4 / OTP 25; `SpaceNova.Trade.Market` was compiled
  with the real cargo catalog and its tests passed standalone (and its
  compile-time catalog guard was shown to fail the build on a mismatch);
  `SpaceNova.Trade` was compiled against in-memory stand-ins for Ecto, Repo
  and Inventory and its sell/buy/rollback flow tests passed. All browser JS
  and Tauri tests pass under Node 22. `mix test` must be run before merging.

### Virtual-joystick mouse steering and SBS headset smoothing (2026-11-22, branch `story_line`)

#### Changed

- Mouse steering is now a full-screen virtual joystick
  (`mouse_steering.mjs`). Mouse movement moves a persistent stick
  deflection: screen centre is neutral, the screen edges are full yaw/pitch,
  with a 5% dead zone and a 1.5 response curve. The deflection holds until the
  pilot moves back to centre (F, Esc, Atlas and capture loss recentre it).
  This replaces the idle-timer rate steering, whose guesses at "the hand
  stopped" from pointer-event gaps caused stop/turn pulses (jank) on
  WebKitGTK. The idle timer, `expire()`, intent window and jitter heuristics
  are removed.
- Sensitivity now means steering-line travel per mouse pixel (1.0 = 1:1),
  stored under a new key, `spacenova:mouse-stick-sensitivity:<id>`.
- The headset (SBS) own-ship view now keeps rotating at the laptop camera's
  body rates (and moving at the ship's velocity) between LAN visual poses,
  and blends each new pose's small error out with the existing
  `OwnShipCameraReconciler` (`headset_pose_prediction.mjs`). Previously it
  chased each ~32 ms pose with a 25 ms settle, which juddered the stars and
  scenery while turning (the cockpit is ship-fixed, so it did not show).

#### Added

- A faint steering line from the crosshair to the stick deflection on the
  laptop (SVG overlay, `#mouse-steering-vector`).
- The same line in the headset: a ship-fixed tube in the cockpit frame from
  the nose to the laptop stick's world direction, with a dot at the tip.
- LAN visual pose fields `steering` {x, y, aspect} and `rates`
  {yaw, pitch, roll} (rad/s), validated in `sbs_relay_world.mjs`,
  `local_visual_pose.mjs` and the Rust relay allowlist
  (`sanitized_visual_pose`). Phoenix never receives either.
- Diagnostics: the headset shows `STICK LINE: <state>` (NO LAN RELAY,
  NO LAPTOP POSE, LAPTOP NOT SENDING STICK, OK); the laptop steering status
  appends SBS STICK SENT / NOT SENT / HEADSET NOT RENDERING.

#### Fixed

- Headset view shimmered constantly, even with the head still: raw phone
  orientation events (sub-degree sensor noise, out of step with the display)
  were applied directly. `HelmetHeadTracking.rotation(time)` now runs a
  One-Euro filter (`HeadPoseFilter`: 1.0 Hz min cutoff, beta 0.05, 1.0 Hz
  derivative cutoff), reset on recenter. Simulated +/-0.5 deg noise:
  frame-to-frame shimmer ~0.9 deg raw -> ~0.18 deg; a 90 deg/s head turn
  lags ~2.6 deg. `rawRotation()` keeps the unfiltered pose.
- Headset jitter while mouse-steering (stopped by Esc): the headset
  extrapolated each LAN pose from its ARRIVAL time, but poses are sent 0-30
  ms after being sampled (publisher coalescing) plus Wi-Fi delay, so every
  pose landed a different amount ahead or behind during a turn. The laptop
  now stamps each pose with its sample time (`t`, laptop clock; passed by
  the Rust allowlist); the headset estimates the laptop->phone clock offset
  as the minimum observed delay over ~3 s (`ClockOffsetEstimator`) and
  extrapolates from the true sample time. Simulated 60 deg/s turn with
  0-32 ms publisher + 0-30 ms Wi-Fi delay: worst per-frame step deviation
  ~0.30 deg (arrival-based) -> ~0.06 deg.
- Headset jitter that grew the longer the mouse stayed captured (Esc and
  recapture reset it): the laptop's client-led camera and Phoenix integrate
  the same commands at different times and nothing pulled them back
  together, so they drifted apart without bound. Whenever a LAN pose was
  briefly late, the headset fell back to the (drifted-away) server
  orientation and snapped back. Fixes: `ClientLedMouseCamera.correctToward`
  pulls the local camera toward the server orientation replayed to now
  (`predictOrientation`) with a 1.5 s time constant (simulated persistent
  0.02 deg/frame mismatch: 36 deg drift after 30 s uncorrected, under 2 deg
  corrected, no per-frame step larger than the mismatch itself); and the
  headset keeps the last laptop pose for up to 500 ms
  (`VISUAL_POSE_MAX_AGE_MS`, was 150) instead of snapping to the server.
- Slight headset jitter on keyboard (WASD) turns: outside the client-led
  mouse camera the laptop relayed the server's last-tick angular velocity,
  which is stale while a key turn ramps up or down (95 deg/s^2), so the
  headset extrapolated at the wrong rate and was corrected every pose.
  `predictOrientation` can now report its final body rates (`ratesOut`);
  the laptop relays those predicted rates (used only while fresh, <100 ms).
- A world update without a visual pose could replace a pending LAN frame and
  strip the cockpit pose; the publisher now carries the latest pose forward
  for up to 100 ms on the same map.

#### Tests

- Browser JS: all `assets/js/game/*_test.mjs` files pass under Node 22
  (the three `three`-dependent model tests were run with `three@0.187.0`
  installed temporarily). New: `headset_pose_prediction_test.mjs`, including
  a jittery-Wi-Fi simulation of a steady 60 deg/s turn at 60 fps: the largest
  deviation of the per-frame rotation step fell from 0.75 deg (old chase) to
  0.11 deg. Rewritten `mouse_steering_test.mjs`, plus an end-to-end test from
  laptop stick to headset line tip through a JSON round trip.
- Tauri `tests/*.test.mjs` pass. The Rust `sanitized_visual_pose` and its test
  were compiled and run in a standalone crate with `serde_json`; the full
  Tauri crate was not built (no GTK/WebKit libraries in that environment).
- No Elixir code was changed in this entry, and `mix precommit` / `mix test`
  were not run (no Elixir toolchain in that environment).

#### Known limitations and manual verification

- The user reported the joystick feels right on the laptop and asked for the
  headset jitter to be fixed next. The headset jitter fix has not been
  manually verified on the S21; nor has the headset line's visibility.
- The `STICK LINE` headset label is a temporary diagnostic; its second line
  shows headset FPS, the share of frames over 25 ms, and the head-sensor
  event rate, to separate dropped frames from sensor noise.
- The user reports the headset is still jittery "all the time, even fully
  still" after the LAN pose prediction; the head filter targets that and has
  not yet been verified on the S21.

### Gaze icon for the flight mode switch (2026-11-21, branch `story_line`)

#### Added

- A cruise/Newtonian icon in the headset cockpit, selected by the usual gaze
  dwell. Prologue step 6 now requires Newtonian flight and tells the pilot to
  press Ctrl+E, which is close to impossible to find blind in an HMD; this
  makes the switch reachable without changing mouse or keyboard control at all.
- The icon's label comes from `flight_mode` in the authoritative world
  snapshot, not from a local guess, so it cannot drift from the real ship. It
  names the current mode first and the consequence second ("CRUISE / CUT
  ASSIST"), and disarms itself until the world confirms the change.
- `FlightControls.toggleMode/0`, now the single place the mode flips, shared by
  the Ctrl+E chord and the icon so the two routes cannot drift apart.

#### Architecture

- The headset still never sends a flight control. The icon relays a **named
  intent** over `helmet_action`; `HelmetManager.gaze_action/2` checks it
  against an allowlist of exactly one action and only while the pilot is in
  the cockpit, then broadcasts to `helmet:control:<player_id>`; the pilot's own
  laptop receives it and applies it through the same `FlightControls` the
  keyboard drives. The cockpit remains the only flight commander, so this is
  not a fourth exception to the channel's read-only rule — it issues nothing.

#### Tests

- Browser JS 424 passing: 6 new in `helmet_mode_icon_test.mjs` and an
  integration case tracing the whole relay from gaze target to allowlist to
  the laptop applying it. Tauri 42, `apps/core` 302, Prologue 14.
- Two guards added earlier in this branch asserted the gaze candidate array
  as an exact literal and broke on each new conditional target. They now
  assert the resting pair plus any conditional spreads, along with each
  target's armed guard, so the read-only intent is enforced without breaking
  on the next addition.

#### Known limitations

- `apps/spacenova_web` still cannot be compiled here (no hex.pm access), so the
  channel handler and `HelmetManager.gaze_action/2` were parse-checked and
  text-asserted, never run.
- No testing in a headset.

### Gaze-reachable death recovery and surrender choice in the headset (2026-11-21, branch `story_line`)

#### Added

- A pilot whose ship is destroyed while wearing an HMD now sees a centred
  cockpit panel reading SHIP DESTROYED and a RECOVER AT EARTH target selected
  by the existing gaze dwell (1 s to arm, 800 ms to confirm). Previously the
  headset had no death handling of any kind: the respawn panel and button
  existed only in the laptop client, so a pilot who died in the headset was
  stranded with no way back that did not involve finding a keyboard blind.
- `helmet_respawn_view.mjs` derives the panel from the world snapshot and the
  in-flight request state, so the wording and the armed/disarmed logic are
  unit-testable without a WebGL context.
- A surrendered captain now raises a cockpit prompt in the headset with three
  gaze targets: RELEASE, SEIZE HOLD and KEEP FIRING. The headset already
  received pilot-scoped surrender state but could do nothing with it, so an HMD
  pilot could neither accept a surrender nor take a hold — which also made
  prologue step 6 impossible to complete in a headset, since it instructs the
  pilot to do both.
- `helmet_surrender_choice.mjs` derives that prompt, with KEEP FIRING resolved
  entirely locally so declining never reaches the server.
- `SpaceNova.World.settle_surrender_for_player/2` resolves the encounter from
  the pilot's own live session, because a headset is never given an encounter
  id to send back.
- `SpaceNovaWeb.HelmetChannel` accepts three world-mutating messages: `respawn`,
  `solar_accept_surrender` and `solar_seize_cargo`.

#### Changed

- While the wreck panel is up it is the **only** gaze-selectable surface. The
  nav switch and HUD panel are hidden and excluded from the raycast, so a pilot
  who has just died cannot open the nav panel by looking slightly off-centre.
- The target disarms itself while a request is in flight and `requestRespawn`
  guards on it, so a held gaze cannot fire two recoveries.
- A refusal re-arms the target and names the reason on the panel rather than
  failing silently, which is the only feedback channel a headset pilot has.

#### Security

- The surrender handlers take **no payload at all**: the phone names no
  encounter, ship, cargo or target. The encounter is resolved server-side from
  the authenticated `helmet_player_id`, and `Core.World.MapServer` refuses a
  `:surrender` outcome with `:enemy_not_surrendered` unless the opponent has
  genuinely yielded, so a forged or mistimed message settles nothing. Seizing
  cargo stays a separate, deliberate choice exactly as it is on the laptop.
- The surrender prompt is additive rather than exclusive — the pilot is still
  flying — and sits below the sight line so tracking a target cannot dwell on
  it by accident. A wreck outranks it: dying closes the prompt.
- The `respawn` handler is deliberately not a ship command and is scoped to an
  authenticated `:viewer`. It accepts nothing from the phone — no coordinates,
  ship, map or player id — resolving the session from `helmet_player_id` via
  `SessionManager.fetch_player/2`. `SpaceNova.World.respawn/1` then re-verifies
  destruction against the map, so a pilot with an intact hull is refused. The
  only reachable outcome is an Earth-orbit restore of the pilot's own ship.
  The channel moduledoc records this as the single documented exception to its
  read-only rule.

#### Tests

- Browser JS suite 417 passing: 7 new in `helmet_respawn_view_test.mjs`, 7 new
  in `helmet_surrender_choice_test.mjs`, and 2 new integration cases covering
  the gaze candidate rules, the client wiring and the server scoping for both
  features. Tauri 42, `apps/core` 302, `SpaceNova.Story.Prologue` 14, unchanged.
- One existing guard was updated rather than worked around: it asserted the
  resting gaze set was exactly `[navSwitch, hudPanel]`, which the surrender
  buttons extend. It now asserts the resting set plus the conditional spread,
  so the read-only intent is still guarded.

#### Known limitations

- **`apps/spacenova_web` was not compiled.** This environment cannot reach
  hex.pm for Phoenix, so the new channel handler was verified by parsing only
  (`Code.string_to_quoted/1`) and by asserting its text from the JS integration
  test. `session.id` and `SessionManager.fetch_player/2` were read from
  `Core.World.SessionManager`, which does compile here, but the handler itself
  has never been run. Run `mix precommit` before trusting it.
- No manual verification in an actual headset.

### Newtonian flight given weight; cruise handbrake removed (2026-11-21, branch `story_line`)

#### Changed

- `Core.World.FlightDynamics` now derives acceleration from the hull's
  `acceleration_g` rather than hardcoding multiples of top speed. One constant,
  `@g_acceleration`, scales g ratings into simulation units and so sets the
  weight of every ship in the game. For the SpaceNova this is 64 u/s^2 against
  the previous 480 (Newtonian) and 240 (cruise).
- Both flight modes now share one envelope. The Newtonian ceiling drops from
  `speed * 1.5` to `speed * 1.0`, so cruise and Newtonian have the same top
  speed and the same acceleration. Cruise is flight assistance on the same
  engine, not a weaker drive; what Newtonian buys is control, not performance.
- `reverse_factor` is new game data on `Core.Ships.Ship`, 0.33 on the SpaceNova,
  applied to negative throttle in cruise only. Full reverse is -105.6 instead
  of -320. Newtonian flight is deliberately not capped: velocity and facing are
  independent there, so a pilot who turns around and burns is thrusting
  forward, and there is no reverse to limit.
- Slowing down now uses the same thrust as speeding up, replacing a separate
  and much larger braking constant. A full stop from top speed takes 5.0 s
  rather than 0.83 s.

#### Fixed

- Switching from Newtonian to cruise no longer deletes lateral momentum. It
  kept `dot(velocity, forward)` and discarded the remainder instantly, so a
  pilot drifting at full speed with the nose across the vector could cancel 320
  units/s in a single tick, for free, with one keypress — a combat exploit that
  made momentum optional. `Core.World.Entity` now carries `drift_velocity`, the
  momentum the assist has not yet cancelled, and the controller bleeds it off
  at the drive's thrust. The same 320 units/s now takes 5.1 s to shed.

#### Why

- At 480 u/s^2 the velocity vector swings at 86 deg/s under perpendicular
  thrust while the nose can only point at 44 deg/s. Momentum therefore never
  lagged behind pointing, and Newtonian flight was functionally identical to
  cruise. At 64 u/s^2 the vector swings at 11.4 deg/s, the nose leads it 3.9x,
  and committing to a vector becomes a real decision.
- Derivations, measurements and the remaining open numbers are in
  `docs/flight-combat-balance.md`.

#### Tests

- `mix test` in `apps/core`: 302 tests, 0 failures. Four new
  `Core.World.FlightDynamicsTest` cases cover envelope parity, the cruise
  reverse cap, the drift bleed-off, and the nose leading the velocity vector.
- Three existing tests were updated because they asserted the old behaviour:
  two hardcoded the former acceleration constants, and one asserted
  `velocity.y == 0.0` after a mode switch, which was the handbrake itself. A
  planetary impact test now ticks until the hull reaches the boundary instead
  of assuming a standing start crosses 4 units in one tick.
- `mix compile --warnings-as-errors` is clean.

#### Known limitations

- `apps/spacenova` and `apps/spacenova_web` were not compiled or tested: the
  environment could not reach hex.pm for Phoenix and Ecto. All edits are inside
  `apps/core` and every outside consumer reads `Core.Ships.Stats` through
  `Stats.calculate/2` rather than matching the struct exhaustively, so the
  added fields should be additive — but run `mix precommit` at the umbrella
  root to confirm.
- `mix format --check-formatted` was not run. The pre-existing tree fails it
  under Elixir 1.17.3 on files untouched here, which indicates a formatter
  version difference rather than a finding.
- **No manual verification.** Every figure above is from simulation, not from
  flying the ship. A 5 s acceleration and a 5 s stop need a cockpit to judge.
- Prologue step 6 still teaches the old static band hold, which this change
  makes much harder than its prompt implies. The Dart's speed and the step
  re-tune are still open.

### SpaceNova rename completed across docs, CI, scripts and config (2026-11-21, branch `story_line`)

#### Changed

- Removed the last 163 Space Nova references in 40 files. Renamed 6 workflow
  files (`.github/workflows/spacenova-*.yml`), 6 docs (`docs/spacenova-*.md`) and
  5 scripts; `scripts/spacenova` and `scripts/spacenova-tunnel` are now the real
  scripts rather than wrappers delegating to `scripts/space-nova`.
- `scripts/spacenova-version.py` renamed from `space-nova-version.py`, which
  fixes `scripts/spacenova`: it already called the new name, so version, release
  and deploy commands were broken against the missing file.
- Production host is now `spacenova.info` (`config/prod.exs`, the
  `PHX_HOST` default in `config/runtime.exs`, registration email resend link,
  Tauri launcher defaults, SBS relay probe and docs).
- All `SPACE_NOVA_*` environment variables renamed to `SPACENOVA_*` with no
  fallback to the old names.
- `window.spaceNovaBandwidth` renamed to `window.SpaceNovaBandwidth`.
- Atlas HUD branding guard now asserts the markup does not contain the old
  name, rather than asserting against the new name it also requires.

#### Verification

- Ran `node --test` in `apps/spacenova_web/assets` (401 pass, 0 fail) and in
  `clients/tauri` (42 pass, 0 fail), and `pytest scripts/test_spacenova_*.py`
  (7 pass).
- `mix precommit`, `mix test` and `mix assets.deploy` were NOT run: no Elixir
  toolchain in the environment used for this change. Elixir edits were limited
  to `config/prod.exs`, `config/runtime.exs` and one URL string in
  `registration_email.ex`; no module names changed.
- Not performed: DNS for `spacenova.info`, EC2 systemd environment rename,
  local deploy shell environment rename, TLS certificate for the new host.

### Player beam range synced with NPC weapons (2026-11-21, branch `story_line`)

#### Changed

- Player beam range (manual twin beams and lock-on) drops from 3,600 to
  540 world units (`Core.Combat.player_attack_range/0`). NPC lasers reach
  420 (Dart) and 380 (Scow), so there is a narrow band where a pilot hits
  without being hit back, and beyond 540 the beam no longer reaches. At 540
  units the 40-unit NPC hit sphere spans about 8.5 degrees in the sight;
  at 3,600 it was about 1.3 degrees.
- On a miss the wing beams now converge on the sight line at 540 units.
- Story step 6 prompt teaches the band: reverse throttle, keep Corsair-17
  between 420 and 540.

#### Why

- Simulated against the real map server with the staged Corsair-17 and a
  fresh SpaceNova (sight on target, every shot hitting): standing still,
  the pilot is destroyed at 10.2 s with Corsair-17 on 185/245 hull. Backing
  off in cruise mode to hold 450-520 units, Corsair-17 surrenders at 16.9 s
  and the pilot takes no damage. The SpaceNova reverses at up to 320 u/s;
  the Dart pursues at 210, so the band can be held by flying.

#### Verification

- New test: every NPC weapon is outranged by the player beam by more than
  0 and at most 200 units. Updated: the long-range hit test (now 500 units,
  inside the band) and the dual-laser test (aims the eye sight, not ship
  centre; it previously passed only because beams converged at 3,600).
- `mix test` core 298 / spacenova 82 / spacenova_web 96, 0 failures;
  `npm test` 400 pass. The simulations were run as throwaway tests and not
  committed.
- Manual verification: none. The band has not been flown in the cockpit.

### Story prologue "First Run": playable prologue (2026-11-21, branch `story_line`)

#### Added

- `SpaceNova.Story` and the pure engine `SpaceNova.Story.Prologue`: the
  nine-step prologue from `docs/story-first-run.md`. Steps advance only from
  server-confirmed events (flight commands the map accepted, Navigation
  snapshots, hails, encounter resolution, tactical start and settlement,
  MapServer docking, validated station dialogue) under a `story_progress`
  row lock; replays and reconnects never double-count.
- Migration `create_story_progress`: `story_progress` (per pilot and
  chapter) and `story_rewards` (once-only payout receipts).
- Consignment of 3 medical-supply crates (accepted from the comms card),
  removed on delivery at Mars; 500 credits, the Helios courier license flag
  and +5 Helios Courier Cooperative standing paid exactly once.
- `Core.Universe.StoryTraffic` and `Navigation.stage_story_contact/3`,
  `clear_story_contacts/2`: private per-pilot story vessels. Vesper-02
  (hailable, protected from attack) and Corsair-17 (hostile, surrenders at
  50% hull through a new `surrender_at` NPC doctrine). They never enter
  shared traffic; other pilots cannot see, hail or attack them, and their
  tactical map actor carries `private_to`, which the world and helmet
  channels use to strip it from every other pilot's stream.
- `ShipCondition.story_patch/2` and `MapServer.station_patch_hull/4`: the
  scripted field patch at Mara Venn's bench (step 8).
- Story topics for Mara Venn, Juno Rook and Eno Kade, added to the normal
  station dialogue list; MapServer still validates room and distance first.
- Cockpit comms card (`#story-comms`, `story_hud.mjs`) with step, speaker,
  objective, checklist, the offered action, skip and resume; the objective
  is drawn in the stereo HUD on the laptop SBS view and the phone headset.
- Channel API: `story` in the world join reply, `story_updated` pushes,
  `story_action` (`accept_consignment`, `skip`, `resume`), `helmet_story`.

#### Changed

- Design change: the consignment is 3 crates, not 6. The SpaceNova's hold is
  4 t, so six 1 t crates could never be loaded; three leave room for one
  seized crate from Corsair-17.

#### Failure rules as built

- Death: normal respawn at Earth; the step is kept.
- Rescue lost (resume past the distress call, retreat, defeat, escape, or
  destroying Corsair-17 instead of accepting its surrender): back to step 5;
  the distress call returns on a later voyage past the Green Starbase.
- Crates missing at Mars: step 9 waits; Helios at Earth reissues the
  consignment once (provisional, prevents a soft lock; awaiting Brad).

#### Verification

- Automated, run in this session from the umbrella root with the full
  dependency set: `mix test` core 297 / spacenova 82 / spacenova_web 96,
  0 failures; `npm test` 400 pass; `mix compile --warnings-as-errors` clean;
  esbuild bundle of `app.js` and `native_game.js` builds.
- Tests added: `story_traffic_navigation_test.exs` (6), staged Corsair
  surrender in `world_test.exs`, hull patch in
  `green_starbase_docking_integration_test.exs`, `prologue_test.exs` (13),
  `story_test.exs` (5, full prologue with payout and replay),
  a channel play-through of steps 1 to 6 plus a lost rescue in
  `world_channel_test.exs`, private-actor stripping in
  `world_stream_policy_test.exs`, `story_hud_test.mjs` (7).
- `mix format --check-formatted` still fails on 118 files that were
  unformatted before this work; the new files are formatted, existing files
  were not reformatted, so `mix precommit` stops at that step.
- Known flaky test, present before this work (3 of 15 baseline runs):
  "authenticated pilot freely switches from AI cruise to deep-space cockpit
  and back" asserts on the Registry right after the map process exits.
- Manual verification: none. The prologue has not been played in the
  laptop cockpit or headset yet.

### Story prologue design: "First Run" (2026-11-21)

#### Added

- `docs/story-first-run.md`: design for an original Solar System storyline
  whose prologue is the new-pilot tutorial. Covers principles (server-verified
  steps, one prompt at a time, skippable), setting, cast, the nine-step
  prologue with the server trigger for each step, failure rules, the Chapter 1
  "Leaked Routes" hook, the systems still to build, and decisions made so far.
- ROADMAP milestone tracking the build.

#### Verification

- Documentation only; no code or tests changed.

### Manual lasers converge on the central sight (2026-11-21)

#### Fixed

- Manual wing lasers fired parallel to the nose from the wing muzzles,
  about 24 world units below the pilot's eye line, but the cockpit camera
  (and the central sight) sits 2.75 scene units above ship centre. A target
  centred in the sight was hit only by a ~2 unit margin of the 40-unit hit
  sphere; drifting ~4 units upward (under half a degree at combat range)
  missed with both beams, so shooting felt like it did nothing.
- `LineOfFire.trace_pair/4` now traces the sight line (pilot eye along the
  nose, server-owned `eye_position/2`) and converges both wing beams on its
  impact point, or on the sight line at maximum range on a miss. Each wing
  still traces its own muzzle-to-aim segment, so a ship physically in the
  way takes that wing's hit. Range, cooldown and damage are unchanged; no
  client ray or target is trusted.

#### Verification

- `line_of_fire_test.exs`: 12/12 pass, run standalone against the real
  `Combat`, `Orientation`, `FlightDynamics` and `LineOfFire` modules. Tests
  updated to place "centred" targets on the real eye line; added coverage
  for the hit zone around the sight (+/-20 units), eye position under roll,
  and a ship blocking one wing.
- Full `mix test` not run (the sandbox cannot reach hex.pm). Not verified in
  game yet.

### Green Starbase launch faced back into the hangar (2026-11-21)

#### Fixed

- Launching from the Green Starbase placed the ship 350 km in front of the
  bay mouth but with `launch_attitude` yaw pi, which points south, back into
  the hangar. Full throttle flew through the open bay and hit the solid rear
  wall after about 4 s; the swept collision then set throttle, speed and
  velocity to 0 and applied impact damage ("accelerates, then drops to 0").
  Launch now faces out of the bay (yaw 0, north).

#### Verification

- New regression test in `green_starbase_docking_test.exs` steps the real
  `FlightDynamics` at full throttle from the launch pose for 10 s and asserts
  no hull contact. Run standalone against the real world modules (with
  `Core.Universe.Sol` and `Core.Combat` stubbed): 4/4 pass with the fix; on
  the old code the new test fails at `:hangar_rear_wall`.
- Full `mix test` not run (the sandbox cannot reach hex.pm).
- Not verified in game yet.

### HMD: stop the "HEAD TRACKING UNAVAILABLE" flash in the cockpit (2026-11-21)

#### Fixed

- The in-cockpit "HEAD TRACKING UNAVAILABLE" panel no longer pops up while
  head tracking is working. Two causes:
  - A 2-second staleness timeout treated a quiet sensor as lost tracking.
    Browsers only fire `deviceorientation` when the angle changes, so
    holding the head still for 2 s flashed the panel and snapped the view to
    straight ahead until the next small movement. The last pose is now held.
  - Every recenter (screen tap, gaze RECENTER, entering VR, orientation
    change) returned no pose until the next sensor event, with the same
    flash. The view now looks straight ahead while the recenter waits for
    its fresh sample.
- The panel now follows the sensor status only: permission denied,
  unsupported browser, or HTTPS required.

#### Verification

- Browser JavaScript suite: 393 tests pass (head-tracking and gaze
  integration tests updated for the held-pose rules; one test added).
- Not verified on the headset yet.

### Pilot HMD smoothing and comfort fixes; predicted mouse look (2026-11-20)

#### Fixed

- Headset entities are smoothed between world updates (Phoenix ~10 Hz, LAN
  relay ~16 Hz) with the same presentation smoothing the laptop uses
  (`entity_smoothing.mjs`). Previously each update replaced every entity and
  the headset camera stepped at the update rate. Fresh snapshots, resyncs,
  map changes and jumps over 1,500 world units snap instead of sweeping.
- The headset render loop holds a single animation-frame request
  (`frame_scheduler.mjs`). A frame queued before the page was hidden used to
  resume alongside the new loop after wake, adding another full stereo render
  per vsync on every screen sleep/wake.
- `/helmet` sets `viewport-fit=cover` (that page only), so Android no longer
  letterboxes the camera cutout in landscape fullscreen; the canvas was
  narrower than the screen and both eye centres sat off the lenses.
- Planetary proximity warnings now reach the headset HUD (computed from the
  world map the phone already receives).
- Encounter holds and surrender offers are drawn only in the stereo cockpit
  HUD; the flat 50/50 DOM cards ignored lens calibration.
- Laser beams reuse pooled meshes over shared unit geometry instead of
  allocating and disposing geometry/materials every frame.
- SBS pointer picking follows the calibrated eye gap.

#### Changed

- SBS eye cameras are parallel (`camera.focus` effectively infinite); lens
  alignment is left to the calibrated centre gap.
- The sight ring is drawn at the depth of what it points at: the cockpit
  control under the head-gaze, otherwise 60 units ahead (same angular size).
- Headset render resolution cap 2.0 (was 1.5); override with localStorage
  `spacenova:pilot_hmd_max_dpr` (1-3). Laptop cap unchanged.
- First-run centre gap -48 CSS px (was +8). Saved calibration unchanged.
- Laptop manual flight: the own ship's orientation and position are predicted
  between server ticks by running the server's turn rules
  (`FlightDynamics.advance_angular_rate`, keyboard and mouse profiles) forward
  from the last authoritative update while replaying the pilot's recorded
  input (`own_ship_prediction.mjs`, capped at 200 ms). Each update restarts
  the prediction; a 45 ms settle absorbs the correction. The existing mouse
  steering filter (`f021007`) is unchanged. Presentation only.

#### Added

- Optional lens distortion correction (beta, off by default): a checkbox on
  the headset setup screen enables a per-eye barrel pre-distortion pass
  centred on the calibrated lens centre. Defaults k1=0.10, k2=0.05; override
  with localStorage `spacenova:pilot_hmd_lens_k` ("k1,k2").

#### Not changed

- Strategic fly-by contacts are still not sent to the headset: the viewer
  channel deliberately withholds contact identities and route state.

#### Verification

- Browser JavaScript suite: 392 tests pass (366 before; 26 added in
  `entity_smoothing_test`, `frame_scheduler_test`, `helmet_display_test`,
  `lens_distortion_test`, `own_ship_prediction_test`, `stereo_math_test`).
- esbuild bundles `js/app.js`.
- Added an ExUnit test (`/helmet` uses `viewport-fit=cover`, `/` does not);
  Elixir suites were **not run** (the sandbox could not reach hex.pm). Changed
  Elixir files were syntax-parsed only.
- No device, headset or browser manual verification has been performed. The
  lens distortion pass has not run on real WebGL hardware.
- `own_ship_prediction.mjs` mirrors `@turn_limits`/`@mouse_turn_limits` in
  `flight_dynamics.ex`; change both together.

### Repository-generated artifact cleanup (2026-11-06)

#### Removed

- Removed five accidental zero-byte command-token files from the Phoenix asset
  project: `FETCH_HEAD`, `core`, `spacenova`, `node`, and `test`.
- Removed the empty root `package-lock.json`; the umbrella root has no
  `package.json`, while the Phoenix asset and Tauri npm lockfiles remain at
  their actual package roots.
- Removed 31 tracked `phx.digest` outputs: 11 fingerprinted copies and 20 gzip
  copies. The 11 undigested static inputs, including every original game SVG,
  remain tracked.
- Added precise ignore rules for the removed root/asset-token files and for
  Phoenix gzip and 32-hex fingerprint output. Existing compiled asset-directory
  and cache-manifest rules remain in force.

#### Verification

- Before removal, `mix assets.deploy` regenerated all 31 tracked digest files
  byte-for-byte; SHA-256 checks passed for every file.
- `MIX_ENV=test mix compile --warnings-as-errors` and `mix assets.build` pass.
- `mix test` passes 358 tests: 238 Core, 48 persistence, and 72 web tests. It
  reports only the existing signed-zero pattern warnings in `sol_test.exs` and
  `world_channel_test.exs`.
- The Phoenix browser suite passes 253 JavaScript tests; the Tauri launcher
  suite passes 12 JavaScript tests. The browser suite retains its existing
  Node module-type warning.
- The local unsigned Tauri Linux release build passes and produces the Debian
  and AppImage bundles only under the ignored `src-tauri/target/` tree.
- `git diff --check` passes. No automated tests were added because this change
  alters repository hygiene only.
- `mix precommit` passes strict compilation and the unused-dependency check,
  then stops at `mix format --check-formatted` on existing repository-wide
  Elixir 1.20 RC formatter drift. No formatter output was applied, and its
  embedded test step was not reached; the full suite was run separately.

#### Manual verification and limitations

- No browser, headset, installer-launch, or signed-release manual verification
  was performed. The signed release workflow requires publishing secrets and
  explicit operator authorization and was not invoked.
- The audited Tauri workflows keep Node, generated bindings, Rust targets, and
  packaged output ignored, but still use `npm install` rather than the stricter
  lockfile-only `npm ci`; changing release dependency policy remains separate.

### Scow defensive combat repair (2026-11-06)

#### Fixed

- Preserved the server-owned NPC firing origin selected by `Core.NPC.AI`
  through `Core.World.MapServer` attack resolution. Merchant cruise or evasive
  movement later in the same tick can no longer move an otherwise valid
  Garnet shot out of range and cause `resolve_npc_attack/2` to discard it.
- Kept the resolution-time checks for current alive state, legal target,
  cooldown, damage, and range. The correction does not extend the Scow's
  380-unit weapon reach or let a merchant pursue a pilot.
- Changed Scow tactical placement to prefer a direction-aware 340-unit
  separation, inside the defensive turret envelope, while retaining the
  existing 520-unit front/side/rear candidates as safe fallbacks when map or
  planetary collision exclusions reject the preferred positions.

#### Tests

- Added a failing-before-fix full-MapServer regression in which a confirmed
  hit provokes an evasive Scow at valid range; its same-tick movement
  previously left the player at 300 hull instead of applying 10 damage.
- Extended world coverage for neutral non-aggression, confirmed provocation,
  authoritative `:laser_fired` publication, exact player damage, Scow
  cooldown cadence, out-of-range rejection, cruise/evasive movement,
  surrendered/destroyed actors, and two-pilot tactical target isolation.
- `mix test apps/core/test/core/npc/ai_test.exs` passes 4 tests and
  `mix test apps/core/test/core/world/world_test.exs` passes 45 tests.
- `mix test` passes 358 tests: 238 Core, 48 persistence, and 72 web tests.
  It reports only the existing signed-zero pattern warnings in `sol_test.exs`
  and `world_channel_test.exs`.
- `mix compile --warnings-as-errors` passes. The modified-file formatting
  check and `mix precommit` stop at `mix format --check-formatted` because the
  installed Elixir 1.20 RC formatter rewrites these pre-existing files and many
  untouched repository files. The unrelated formatter output was not applied;
  `mix precommit` therefore did not reach its embedded test step.

#### Manual verification

- Manual browser and SBS/headset combat verification was not performed.

### Milestone A — Persistent player domains

- Added account registration, authentication, inventory, fleet, two ship loadouts, preferences, titles, and starter-state provisioning.
- Added catalog-aware equipment and ship ownership operations.

### Milestone B — Persistent-state hardening

- Made registration and equipment replacement atomic, ownership scoped, and constraint backed.
- Added row locking and concurrent mutation tests to prevent inventory and loadout duplication.

### Milestone C — Ship stats and authoritative world

- Added configurable ship/equipment catalogs and pure derived ship statistics.
- Added the supervised `1-1` map, in-memory player sessions, server-owned bounded movement, deterministic ticks, and transport-neutral world events.

### Milestone D — Authenticated browser flight

- Added credential login, short-lived signed socket authentication, and the authenticated world channel.
- Added the Canvas 2D sector client, original placeholder art, HUD telemetry, authoritative interpolation, movement synchronization, and disconnect cleanup.
- Added `demo_pilot` and `wing_pilot` development accounts for browser testing.

### Milestone D.1 — Continuous mouse navigation

#### Added

- Added classic click-and-hold canvas navigation: the ship continuously retargets toward the held pointer at a throttled cadence, including while the camera moves beneath a stationary cursor.
- Added pointer-capture lifecycle handling for release, cancellation, lost capture, window blur, and document visibility changes.
- Added focused JavaScript tests for click navigation, throttling, camera-aware retargeting, redundant-command suppression, the near-ship dead zone, and cancellation safety.

#### Preserved

- Movement remains server-authoritative: the browser sends destinations only, while the world simulation continues to validate map boundaries and own ship positions and speeds.

#### Verification

- Graphical ship flight and continuous mouse navigation were manually verified.
- Two-player synchronization is covered by automated channel tests and awaits manual verification in two browser sessions.

### Milestone E — Server-authoritative NPC combat

#### Added

- Added the configurable original `Rift Skirmisher` NPC definition with deterministic sector `1-1` spawns and provisional combat, movement, patrol, and respawn values.
- Added pure deterministic combat mechanics for legal targets, range, tick-based cooldowns, non-negative damage, shield absorption, hull damage, and destruction.
- Added pure `idle`, `patrol`, `pursue`, `attack`, and `destroyed` NPC decisions with deterministic local patrol routes.
- Extended the map process with world-owned NPC state, AI ticks, player and NPC health, selected targets, laser attacks, NPC removal, and tick-based respawning.
- Added authenticated `select_target`, `clear_target`, and `laser_attack` channel intentions plus authoritative targeting, NPC-state, damage, destruction, and spawn events.
- Added a catalog-defined Phoenix pulse emitter so existing pilots have combat damage without login-time inventory mutation.
- Added right-click and nearest-hostile targeting, target hull/shield telemetry, a Space/click fire control, NPC labels and indicators, animated beams, shield/hull impacts, explosions, and server-driven HUD health.
- Added focused Core, world, channel, concurrency, disconnect, and JavaScript targeting/combat tests while preserving the navigation suite.

#### Verification

- `mix compile --warnings-as-errors`, `mix test`, `mix precommit`, `mix assets.build`, the JavaScript test command, and `git diff --check` pass.
- The Elixir suite has 78 passing tests with no failures: 32 Core, 30 persistence, and 16 web/channel tests.
- The JavaScript suite has 16 passing tests with no failures, including all Milestone D.1 pointer-navigation regressions.

#### Limitations

- The complete browser combat encounter and two-browser observation flow have not yet been manually verified.
- Destroyed players do not respawn; ammunition, rewards, loot, PvP, spatial partitioning, multi-node ownership, and live-state recovery remain out of scope.
- Initial NPC and weapon values are provisional balancing data.

### Milestone E.1 — Classic combat controls, persistent target lock, and action hotbar

#### Added

- Added authoritative `engaged_target_id` state alongside selected `target_id`, plus explicit combat engage, disengage, and structured hotbar-action commands.
- Added a server-defined ten-slot action catalog. Slot 1 contains the existing Phoenix pulse emitter; slots 2 through 0 are safe empty placeholders and do not mutate inventory or ammunition.
- Added map-tick automatic player attacks with server-owned range, damage, cooldown, destruction, and validity enforcement. Out-of-range engagement pauses without moving the player and resumes when range becomes valid.
- Added idempotent repeated engagement, automatic target/engagement clearing on invalidation and destruction, preserved movement destinations during combat, and clean respawn/disconnect lifecycle handling.
- Added left-click rendered-NPC hit testing before navigation capture while preserving empty-space single-click and click-and-hold movement. Existing right-click targeting remains available.
- Added replicated combat-facing state and smooth shortest-path ship rotation toward moving engaged targets, independent from navigation direction.
- Added a responsive bottom-center hotbar with number-row and click activation, Space engagement, Esc cancellation, and distinct selected, active, empty, and authoritative-cooldown visuals.
- Added keyboard guards for repeated keys, modifier chords, form controls, buttons, and content-editable fields.

#### Tests

- Added Core coverage for the action catalog, distinct selection/engagement, tick-owned automatic fire, cooldown enforcement, range pause/resume, concurrent movement, cancellation, invalid/repeated actions, automatic destruction, player destruction, disconnect cleanup, and respawn lock clearing.
- Added channel coverage for hotbar definitions, explicit engagement/action commands, empty/invalid slots, repeated engagement, cancellation, and multiplayer state synchronization.
- Added JavaScript coverage for left-click target interception without movement, render-dimension hit testing, slots 1 through 0, input/key-repeat guards, combat-facing precedence, moving targets, navigation-facing restoration, and wrap-safe rotation smoothing.

#### Verification

- `mix compile --warnings-as-errors`, `mix precommit`, `mix assets.build`, and `git diff --check` pass.
- `mix test` passes with 84 tests: 37 Core, 30 persistence, and 17 web/channel tests.
- The JavaScript suite passes 21 tests across 16 top-level cases, including all prior pointer-navigation regressions.
- Manual browser verification confirmed navigation, NPC targeting, persistent laser engagement, combat facing, and circular combat maneuvering.
- Broader two-browser observation remains deferred.

#### Limitations

- Slots 2 through 0 intentionally have no assigned action. Ammunition, rockets, abilities, consumables, and equipment assignment remain future work.
- Destroyed player recovery, rewards, loot, PvP, and persistent/multi-node live world state remain out of scope.

### Milestone E.2.1 — Modular cockpit HUD, movable windows, and persistent layouts

#### Added

- Added a reusable cockpit window manager with unique window IDs, desktop defaults, title-bar-only Pointer Event dragging, pointer capture, focus ordering, viewport clamping, lock/unlock mode, collapse/expand, hide/restore, reset, and keyboard arrow positioning.
- Added versioned, failure-safe local layout persistence namespaced by the non-sensitive numeric player ID. Position, visibility, collapsed state, and HUD lock state survive refreshes; incompatible or malformed data safely falls back to current defaults.
- Converted ship telemetry and authoritative target/combat telemetry into standardized cyan/blue and hostile orange cockpit windows while preserving every existing combat action and health indicator.
- Replaced the minimap painted into the main space canvas with one dedicated, resize-aware, throttled minimap canvas that consumes the same interpolated entity collection and authoritative map boundaries.
- Added a compact cockpit settings surface, window visibility menu, narrow-screen horizontal dock, reduced-motion behavior, and pointer boundaries that prevent cockpit interactions from reaching the navigation canvas.
- Kept the ten-slot action hotbar anchored at bottom center and outside the window manager, preserving number-row, Space, Esc, click, empty-slot, and authoritative cooldown behavior.

#### Tests

- Added JavaScript coverage for unlocked and locked dragging, title-bar capture cleanup, collapse/expand, hide/restore, defaults reset, persistence/restoration, corrupted or unavailable storage, viewport clamping, resize docking, canvas input isolation, keyboard movement, hotbar-key preservation, reduced motion, minimap projection, render throttling, and lifecycle cleanup.
- Extended the authenticated game-page test to verify the per-player layout namespace, exactly three cockpit windows, one minimap canvas, the HUD controls, and the unchanged hotbar surface.

#### Verification

- `mix compile --warnings-as-errors`, `mix test`, `mix precommit`, `mix assets.build`, and `git diff --check` pass.
- `mix test` passes with 84 tests: 37 Core, 30 persistence, and 17 web/channel tests.
- `npm test` passes 38 JavaScript tests across 29 top-level cases, including all existing navigation and combat regressions.
- Manual browser verification of the E.2.1 cockpit has not been performed. The complete layout-editing, persistence, resize, navigation, and combat acceptance flow remains required before graphical sign-off.

#### Limitations

- At the E.2.1 milestone boundary the minimap was display-only; Milestone E.2.2 supersedes that limitation with server-authoritative minimap navigation.
- Layouts are local to one browser profile and are not synchronized through the account database.
- Broader multiplayer validation, multiplayer expansion, recovery, rewards, ammunition, loot, PvP, and persistent or multi-node live world state remain deferred.

### Milestone E.2.2 — Interactive and scalable minimap

#### Added

- Added locked-HUD minimap click and click-and-hold steering through the existing pointer-navigation lifecycle. Minimap gestures project into authoritative map boundaries and submit destination intentions without changing local entity positions, combat state, or server-owned movement rules.
- Added visible minus and plus controls to the minimap header. Each activation changes the floating minimap width by 40 pixels, bounded from 192 to 520 pixels and clamped to the available viewport.
- Persisted the minimap width in the existing version-1, per-player cockpit layout payload. Layouts saved before the width field existed retain all coordinates, visibility, collapse, and lock state while adopting the 272-pixel default.
- Kept size controls interactive while the HUD is locked. The compact horizontal dock continues to own narrow-screen panel sizing while retaining the selected floating width for supported viewports.

#### Tests

- Added JavaScript regression coverage for locked sizing controls, exact 40-pixel steps, rendered width application, automatic persistence and reload restoration, legacy payload compatibility, reset persistence, configured bounds, viewport bounds, and compact-dock behavior.
- Preserved and reran the existing JavaScript navigation and combat regressions, including continuous minimap steering, projection after CSS resize, active-combat isolation, cancellation cleanup, and server-authoritative destination submission.
- Extended the authenticated game-page test to require exactly one visible decrease control and one visible increase control.

#### Verification

- `mix precommit` passes with 84 Elixir tests: 37 Core, 30 persistence, and 17 web/channel tests.
- `npm test` passes 46 JavaScript tests across 37 top-level cases.
- The focused authenticated game-page test passes 3 tests, `mix assets.build` passes, and `git diff --check` passes.
- Manual browser verification was not performed. Minimap sizing, persistence across reload, locked-HUD controls, responsive docking, and click-and-hold steering still require graphical acceptance at the supported viewport sizes.

#### Limitations

- Layout size remains local to one browser profile and is not synchronized through the account database.
- On compact viewports the horizontal dock intentionally overrides the floating minimap width; the persisted width is used again when the cockpit returns to floating mode.

### Milestone E.2.3 — Server-authoritative laser toggle controls

#### Added

- Replaced ambiguous engagement shortcuts with one atomic `Core.World`/map/channel laser toggle shared by Ctrl and the slot-1 action. Toggle-off preserves the selected target and clears only active engagement; Escape retains explicit clear-and-disengage behavior.
- Reworked the server action catalog around explicit action ID, type, and activation mode. Slot 1 now contains toggle-mode X1 ammunition linked to, but distinct from, the existing Phoenix pulse-emitter weapon; no inventory item, rocket, or consumable was added.
- Preserved the pulse emitter's server-owned damage, range, and cooldown state across toggles, preventing stop/resume from accelerating its firing cadence.
- Added correct `ControlLeft`/`ControlRight` handling, repeat and Ctrl-chord rejection, reserved-Space unavailable messaging, metadata-driven hotbar active state, and authoritative `AUTOFIRE`/`STANDBY` presentation.
- Kept NPC selection independent from activation, retained destruction and clear lifecycles, and restored gameplay focus when the main canvas is clicked without consuming native cockpit-button or editable-field keyboard behavior.

#### Tests

- Added Core regressions for direct, slot, and alternating toggles; selection-preserving stop/resume; explicit clear; sequential NPC destruction/selection; cooldown preservation; and invalid, empty, unauthorized, destroyed-player, and missing-target handling.
- Extended channel coverage for X1 action metadata, shared toggle state, ignored spoofed toggle fields, multiplayer engagement/disengagement broadcasts, retained selection, and fresh activation.
- Added JavaScript coverage for both physical Ctrl keys, `event.ctrlKey`, held-key suppression, modifier chords, reserved Space behavior, and metadata-driven active indicators while retaining every existing cockpit, minimap, navigation, targeting, and rotation regression.

#### Verification

- `mix precommit` passes 87 Elixir tests: 40 Core, 30 persistence, and 17 web/channel tests.
- `npm test` passes 48 JavaScript tests across 39 top-level cases.
- `mix assets.build` and `git diff --check` pass.
- Manual browser verification was not performed. Ctrl/X1 alternation, retained-target stop/resume, Space messaging, canvas focus restoration, minimap preservation, and two-browser synchronization remain pending.

#### Limitations

- Slots 2 through 0 remain empty. Space reserves a future single-shot rocket but does not create a rocket attack.
- X1 is currently a non-inventory action identity; configurable ammunition selection, quantities, consumption, X2/X3/X4, rockets, and other hotbar assignments remain future work.


## 2026-11-01 — Experimental SBS branch
- Added optional 3D cockpit and stereoscopic dual-eye renderer with Three.js.
- Kept the original Canvas 2D mode and existing Phoenix combat/navigation contracts.
- Added render-only world coordinate and per-eye pointer projection utilities/tests.
- Added a display selector, keyboard fallback, setup dependency and design notes.
- Build and real browser/headset verification pending; server is still XY only.


### SBS cockpit visibility follow-up
- Shrunk/repositioned 3D cockpit readouts and made eye-aspect fitting adaptive.
- Thinned and repositioned canopy beams toward peripheral eye views.
- Hid the desktop controls hint in stereo mode; added viewport-fit tests.
- First in-browser SBS rendering observed in user screenshot, but revised
  geometry and headset compatibility still require manual verification.


### 2026-11-01 — Navigation Computer V1 (`sbs`)
- Added an SVG sector overview with coordinate input, eight-point course drafts,
  route preview, and server-reported helm/position telemetry.
- Implemented `plot_course` with full server-side validation and deterministic
  ordered waypoint progression, plus session-bound `stop_navigation`.
- Manual `move` cancels autopilot; destruction also clears a course.
- Preserved Classic 2D, single-view Three.js, and dual-eye SBS render modes.
- Added Core, channel, and pure JavaScript tests. Static JS checks and partial
  geometry checks passed; full automated suites and manual browser verification
  remain outstanding.


### SBS branch — XYZ world and sector atlas transition (2026-11-01)
- Made XYZ authoritative on the server with bounded altitude and full 3D
  Euclidean navigation and combat range.
- Added backwards-compatible `position_3d`, `destination_3d`, `route_waypoints_3d`
  and sector `volume` fields to the wire snapshots.
- Retired Classic 2D from the gameplay view selector: Three.js single-view
  and true dual-eye SBS are the only presented cockpit views.
- Recast the top-down SVG chart as the sector atlas with Z altitude selection
  and real XYZ route distances; legacy minimap is telemetry-only.
- Added spatial visualization, height interpolation and regression tests.
- Full suite, asset compilation and in-browser verification remain pending.

### SBS branch — remove legacy 2D flight fallback (2026-11-01)

- Removed the legacy 2D ship/grid/stars rendering pipeline from `client.js`.
- Replaced its Canvas 2D input canvas with a transparent DOM pointer target.
- Restricted `V` and the selector to 3D/SBS; added display-mode tests.
- Missing WebGL now reports an error rather than activating an obsolete view.
- The flat navigation atlas and 3D cockpit CanvasTexture readouts remain.


### SBS branch — Manual Cruise/Newtonian flight (2026-11-01)
- Added `Core.World.FlightDynamics`: server-owned signed thrust, velocity,
  attitude, sector bounds and two flight physics modes.
- Added authenticated `flight_controls` commands and 3D/SBS keyboard piloting.
- Flight keys follow the original Space Rogue layout with a modern reverse
  throttle extension; `Ctrl+E` toggles flight physics.
- Added HUD readouts and Core/Channel/browser regressions.
- Browser flight-control tests passed in isolation; run full local suites and
  evaluate flight handling in Firefox before treating it as production ready.

### SBS branch — corrected flight axes and throttle (2026-11-01)

- Reassigned W/S to forward/reverse throttle ramp while held.
- Mapped arrows to pitch, A/D to yaw, Z/C to roll, and F to release steering.
- Corrected 3D camera orientation using an explicit forward vector and
  roll-adjusted camera up vector, matching server-positive yaw/pitch.
- Added live heading, pitch, roll indicators and deterministic input/basis tests.
- Atlas input release is now silent, avoiding cancellation of an active route.

### SBS branch — finalized player flight keymap (2026-11-01)

- W/S pitch up/down; A/D yaw left/right; Q/E roll left/right.
- = accelerates and - decelerates signed throttle, including reverse.
- Throttle keys are hold-to-ramp in normalized 10% steps every 120 ms,
  independent of OS key repeat; numeric keypad +/- are supported.
- Preserved Ctrl+E for Cruise/Newtonian switching and F to release steering.
- Updated UI instructions and automated mapping/modifier tests.

### SBS branch — pitch-down responsiveness fix (2026-11-01)

- S can pitch continuously down through vertical, no +/-89-degree cutoff.
- Most recently pressed pitch key takes precedence during W/S overlap.
- Flight HUD shows whether UP/DOWN pitch input is currently registered.
- Regression tests cover key reversal, +/- pitch symmetry and inverted camera basis.

### SBS branch — make web asset rebuild reliable from umbrella root (2026-11-01)

- Added root-level Mix `assets.setup`, `assets.build`, and
  `assets.deploy` aliases that explicitly execute the web child's aliases.
- Prevents repeated testing of outdated cockpit JavaScript after source pulls.
- Documented checking the built `app.js` for the latest `lastPitchKey` code
  before diagnosing the W/S and obsolete X key mapping.

### SBS branch — smooth, capped pitch/yaw/roll (2026-11-01)

- Added server-owned angular velocity, per-axis turn acceleration/braking
  and capped angular rates, with smooth opposite-key reversals.
- Changed pitch/yaw/roll integration to trapezoidal angular displacement.
- Added shortest-path wrapped-angle rendering interpolation for 3D and SBS.
- Added turn-rate telemetry on cockpit and stereoscopic HUD.
- Added browser interpolation tests, server angular-dynamics tests and
  socket telemetry assertion; full Mix suite must run on the laptop.

### SBS branch — thrust follows current nose (2026-11-01)

- Corrected Cruise Flight to integrate a signed forward-speed scalar and
  project world-space velocity along the ship's live heading every tick,
  removing unintended prior-course drift after turning.
- Newtonian thrust continues to use the live nose while retaining
  momentum; switching to Cruise converts forward momentum and removes
  sideways drift.
- Added regression tests for turn-before-thrust, turn-while-moving,
  pitched climbs, negative throttle, and Cruise/Newtonian transitions.
- Reset cruise speed on legacy movement, atlas route and navigation stop.

### SBS branch — Space Rogue manual red laser firing (2026-11-01)

- Added Space hold-to-fire, server-authoritative nose-aimed 3D raycasts
  against living NPCs, including misses consuming real weapon cooldown.
- Separate red manual laser beams with glowing streaks in 3D and SBS;
  damage and beam endpoints are replicated by authoritative events.
- Left existing Ctrl/slot-1 automatic fire intact; added L as an original-
  style shortcut for automatic X1 fire and T for nearest-hostile targeting.
- Added ray collision, no-lock fire, session anti-spoofing, cooldown and
  keyboard regressions. R weapon cycling remains deferred.

### SBS branch — simplify combat interface and protect Space input (2026-11-01)

- Removed large right-hand target information panel and its toggle button,
  while preserving 3D/SBS target display and minimal hit/miss messages.
- Removed panel from saved-layout definitions and visibility menu.
- Captures Space keydown/keyup to stop button focus from consuming the
  laser trigger or inadvertently toggling autofire.
- Added layout persistence and keyboard-focus regression tests.

### SBS branch — body-relative quaternion orientation (2026-11-01)

- Replaced fixed-world Euler attitude for simulation and aiming with a
  normalized body-relative quaternion, retaining old Euler telemetry.
- Updated cruise and Newtonian thrust, manual laser ray, 3D/SBS camera
  and other player meshes to share authoritative orientation.
- Added shortest-path quaternion slerp and actual nose-based HUD heading,
  pitch and bank readouts plus body-relative regression coverage.

### SBS branch — dual wing-mounted laser hits (2026-11-01)

- Replaced single visual-offset shot with two server-positioned,
  body-relative laser rays from symmetric cockpit/wing emitters.
- Traced independent ray/target intersections using authoritative
  orientation, 3D NPC collision spheres, and the existing weapon range.
- Combined concurrent hits in one authorized burst and single cooldown;
  damage is not doubled if both rays connect with the same target.
- Broadcast per-wing endpoints, collision flags and impacted NPC states;
  client applies all damage states and draws two red beams and hit flashes.
- Aligned NPC render positions with collision geometry and included
  twin wing beams on existing targeted automatic fire.
- Added paired-hit, miss, yaw/roll, multi-target and world damage tests.

### SBS branch — 5× pulse emitter range and explicit laser hits (2026-11-01)

- Increased server-enforced player pulse laser range from 720 to 3,600 units
  for wing-mounted manual fire and automatic X1 engagements.
- Added 3,200-unit positive hit/actual NPC damage regression and out-of-range
  negative tests while preserving existing cooldown and total damage.
- Added HIT N/2 and MISS confirmation with server-reported shield/hull damage
  in mono and stereo cockpits; reticle changes color for 1.6 seconds.
- Added selected-target range in world units with IN RANGE/OUT OF RANGE and
  shield/hull readings directly on the stereoscopic cockpit HUD.
- Extended dual red beam rendering to 550ms, increased thickness and impact
  flash visibility; existing server-owned beam/impact geometry is unchanged.

### Sector 1-1 demo — one original-inspired Dart fighter (2026-11-02)

- Replaced the three `rift_skirmisher` demo spawns with one deterministic
  `dart` pirate fighter at (1480,1000), preserving the existing
  authoritative AI and spawn/destruction/respawn event lifecycles.
- Mapped the original Space Rogue Dart's documented 245 armor to
  245 hull; shield and laser values remain explicit provisional
  balance values pending faithful directional-shield/weapon systems.
- Added lightweight procedural Three.js Dart geometry in orange with
  sweeping delta wings, pointed nose, small dark canopy, vertical
  dorsal fin, exhaust ports and the existing target-selection ring.
- Added Dart orientation, ship-model and NPC target-facing tests;
  rewrote the multi-NPC-dependent simulation and channel tests for
  the single-Dart demo, including destruction and delayed respawn.
- Left the current cockpit, player flight, twin laser hit logic,
  damage authorization and bounded AI control unchanged.

### Solar System Atlas V1 — Sun through Pluto (2026-11-02)

- Replaced the tactical sector map as the initial Atlas screen with a
  custom SOL overview displaying the Sun, eight planets and Pluto.
- Added mean astronomical distances in AU, orbital periods, selectable
  body details, differentiated colors, orbital rings, compressed radius
  projection and an inner-planets magnification.
- Preserved the working Sector 1-1 XY/Z route planner under its own tab.
  Planet selections are display-only and cannot send map coordinates.
- Added regression tests for ordering, Pluto's dwarf-planet category,
  scaling, SVG object rendering, view changes and isolation of
  existing tactical waypoint drafts.
- Documented that planet positions are schematic: no live ephemerides,
  interplanetary flight or encounter simulation has been added yet.

### Default Atlas launch instead of cockpit (2026-11-02)

- Launch `/play` with the Solar System Atlas visible from the first
  HTML paint, and call `NavigationComputer.open()` during JS boot
  after flight and laser input handlers are ready but before socket
  connection. Prevent immediate cockpit interaction while Atlas is open.
- Retain the existing `M`, `Esc` and Return to cockpit controls,
  3D/SBS renderer, world socket, server-side Sector 1-1 Dart and
  tactical route planner.
- Add regression coverage for initial open, idempotent repeated opens,
  closing the Atlas, and restoring cockpit readiness.

### Peaceful entry and SOL navigation prototype (2026-11-02)

- Disabled startup Dart spawning in the production authoritative map:
  Sector 1-1 now begins free of encounters and players cannot take NPC
  damage while examining the initial Atlas.
- Added explicit server-only NPC encounter spawn/clear APIs. Production
  encounters now end on destruction rather than restarting endlessly.
- Added `Core.Universe.Sol` and independent supervised
  `Core.Universe.Navigation`, keyed by authenticated player identity,
  with bounded game-scaled interplanetary transit, arrival and abort.
- Integrated SOL course requests and broadcasts in the Phoenix
  WorldChannel; no client-controlled player ID or AU-to-sector coordinate
  translation is accepted.
- Added Solar Atlas route controls and schematic moving transit marker,
  separate from the still-functional Sector 1-1 XYZ tactical planner.
- Updated combat fixtures and added Elixir and JS tests for peaceful
  entry, explicit encounters, Sol catalogue, route validation, progress,
  abort and server/client state isolation.

### Two real-time propulsion modes and sublight SOL cruise (2026-11-02)

- Superseded 12–120-second game-timer voyages with constant-speed
  interplanetary sublight cruise through deliberately compressed SOL
  gameplay coordinates. Accurate AU references remain separate.
- Added authoritative per-pilot SOL coordinates, distance travelled,
  fixed cruise drive speed and independent voyage state, advanced on the
  same one-second clock as all players. No clock fast-forwarding.
- Added server API guards preventing cockpit flight, target/combat and
  weapon operations while a pilot is in sublight transit.
- Engaging cruise cancels old local autopilot movement and combat lock.
- Atlas displays sublight drive speed, route progress and minute:second
  ETA; cockpit indicates that flight controls are locked during transit.
- Added V2 regression tests for sample travel times, concurrent voyages,
  sublight position interpolation and propulsion-mode exclusivity.
 
### EncounterDirector classification without tactical handoff (2026-11-03)

- Added `Core.Universe.EncounterDirector` for classification of genuine
  sensor-derived SOL close passes using NPC disposition, owning faction,
  Zone of Control and server-provided faction standing.
- Identified Sentinel-07 as a Venus patrol; preserved all six existing
  routes, schedules, cargo and player-independent movement.
- Returned encounter classification in private per-pilot navigation
  snapshots and one-time events; retained existing strategic flyby mode
  and continuous interplanetary cruise.
- Updated ordinary cockpit encounter text for neutral flyby, patrol
  attention and hostile contact; no combat/inspection promise.
- Added deterministic director tests and a hostile navigation regression.
- Test execution: not run here (Elixir/Mix unavailable); live browser
  verification remains outstanding. No faction reputation persistence,
  tactical instances, interception, random spawns or NPC combat added.


### Strategic encounter modal and pilot cruise hold (2026-11-03)

- Changed real SOL close passes from passing notifications to a
  server-authoritative, pilot-scoped travel hold with a pending decision.
- The pilot's location, voyage progress and ETA freeze during the hold.
  NPC vessel traffic and all other pilots continue independently.
- Added authenticated `solar_resolve_encounter` with strict encounter ID
  and action validation. Hail remains read-only and sensor-range checked;
  Continue resumes the original route without a position reset.
- Added centered modal encounter decisions to normal cockpit/Atlas and
  duplicated per-eye panels for SBS. Updated Atlas and helm status.
- Added regression cases for hold/reconnect state, isolation, travel
  completion after resolution, and invalid client decisions.
- No physical tactical encounter/combat or restart durability yet.
  Mix, npm, asset build and browser/HMD verification are still pending.

### Encounter regression correction (2026-11-03)

- Updated the two-pilot hold test to account for independent Mars-route traffic:
  pilot 732 can also encounter a vessel, so attempting to resolve pilot 731's
  courier ID correctly yields `:encounter_mismatch`, not `:no_pending_encounter`.
- Verify pilot 732 can resolve its own contact and continue moving while pilot
  731 remains paused. No runtime encounter behavior was changed.
- User-reported initial run: 11/12 core navigation tests, 18/18 Phoenix
  channel tests, and asset build succeeded. Revised test awaits execution.

### LAN-accessible development endpoint (2026-11-03)

- Changed the default development Bandit interface from loopback
  `127.0.0.1` to `0.0.0.0`, supporting an external SBS headset without
  requiring the former `SPACENOVA_LAN_HMD=1` launch flag.
- Added `SPACENOVA_LOOPBACK_ONLY=1` to opt into a restricted local-only
  listener on untrusted networks. Production endpoint configuration is unchanged.
- Not verified on physical headset; run from a trusted LAN and use the
  laptop's IPv4 address for remote device connections.


### Encounter popup delivery and HMD overlay (2026-11-03)

- Restored the direct `solar_encounter_started` listener in the laptop
  cockpit so its server-held encounter popup opens on first notification.
- Preserved snapshot-based reconnect recovery and keyboard-modal behaviour;
  the Atlas is inert while the popup is awaiting a decision.
- Added a filtered, read-only SOL encounter subscription for the separate
  phone headset and a per-eye alert; decisions still use the laptop's
  authenticated WorldChannel.
- Added headset view and channel privacy regression tests; no combat,
  trade or tactical travel changes were introduced.
- Tests and real headset/browser verification were not run in the
  editing environment.

### Procedural SOL encounters (2026-11-03)

- Corrected the scarcity of close-pass events after an Earth–Venus departure:
  a shared real-position traffic vessel is now launched on a converging
  route for each departure in the current playtest configuration.
- Randomized trader/patrol/raider type and meeting phase in the server.
- Added 32-ship procedural limit and 15-minute expiry, preserving the
  six scheduled ships and existing NPC independence.
- Maintained an established radio channel for the exact pilot-held
  pending contact; unrelated hails remain range-gated.
- Added collision-of-trajectories and lifecycle regressions and extended
  channel arrival test for multiple decisions. Tactical fights remain
  unimplemented; no Mix execution available in the editing environment.



### Enter real 3D combat from a hostile SOL encounter (2026-11-03)

- Added a server-validated **Engage / Enter combat** action for hostile
  and patrol-attention close passes. Neutral contacts remain unchanged.
- Instantiated one Dart-class local opponent per pilot encounter, named
  for the contacted vessel, with validated map-space spawn near the ship.
- During tactical combat only, unlock conventional cockpit controls,
  preserve frozen SOL travel progress, and keep the current real planet
  visible to avoid concealing collision hazards.
- Verified-map-victory and explicit retreat both resume the original
  interplanetary route. Retreat cleans stale target locks.
- Paired HMD now subscribes to pilot's real planetary map and remains
  display-only.
- Added core world and Phoenix channel tests. The tactical scene currently
  reuses the existing orbital region (not isolated mid-space). Tests and
  physical headset acceptance await running on the user's workstation.

- On server-confirmed pilot defeat, canceled the held SOL voyage and
  cleaned the NPC so the player can reconnect at their departure planet.
  Added authorization regression tests for defeated ships.
- Reused the original swept-wing Dart model for unique tactical NPC IDs
  and limited an encounter NPC's auto-targeting to its owner.


### Neutral trader tactical attacks (2026-11-03)

- Added an explicit **Attack vessel** encounter action for peaceful traffic,
  including procedural Harbor traders; retained existing Hail and Ignore.
- Opened server-authorized tactical combat for pending neutral flybys
  while keeping encounter ownership and held SOL cruise enforced.
- Neutral NPCs now remain passive until hit, then can retaliate; raiders
  and hostile patrol contacts still pursue immediately.
- Updated UI copy and added JS, Core World and Phoenix channel regressions.
- Trader-specific models, reputation/penalties, trade inventory outcomes
  and actual loot remain future work. Tests still require local execution.


### Scow trader hull (2026-11-03)

- Introduced **Scow** as a separate Core NPC ship definition (210 hull,
  10-damage laser, slower movement) rather than reusing Dart stats.
- Annotated existing scheduled/procedural merchant and courier traffic
  with a server-owned Scow class; surfaced it through encounter
  snapshots and authenticated tactical entry.
- Added a distinctive procedural blue, rounded-bow cargo vessel and
  Scow model selection in the shared Three.js/SBS renderer.
- Expanded Core World, traffic and Phoenix channel regression tests,
  and added Node tests for the model's identity and dimensions.
- Flight, surrender, jettison, reputation and loot behavior remain
  future work; this commit does not claim these are implemented.
- Elixir suites and physical browser/HMD verification still pending.


### Scow graphics and damage-model audit (2026-11-03)

- Corrected missing Scow graphics in the strategic close-pass preview:
  type-aware view now selects the actual new blue cargo model and
  preserves it for a pending paused encounter.
- Added the authoritative tactical NPC `ship_class` to world snapshots,
  consumed by laptop and SBS headset with a shared type resolver.
- Display selected ship class in the cockpit target HUD.
- Added end-to-end model identity, classification and preview tests;
  the code is not yet verified on a running HMD.
- Audited original Space Rogue mechanics: fore/aft shield hemispheres,
  global hull armor and disableable ship systems. Current pooled
  shield/hull damage is unchanged; detailed impact behavior is a
  future combat milestone, not part of the rendering fix.


### Course-driven Scow interception (2026-11-03)

- Tactical Scows now inherit authenticated SOL origin and destination
  instead of selecting the square `idle -> patrol` NPC pattern.
- Added server-owned `Core.NPC.CruiseRoute` projection into a safe local
  straight transit lane, avoiding planetary exclusion geometry.
- Added distinct moving `:cruise` merchant behavior: neutral ships
  do not chase; provoked ships can fire their turret while flying onward.
- Serialized stable NPC bearing and course endpoints for both desktop
  and paired SBS HMD renderers.
- On crossing the lane's endpoint, automatically remove the Scow,
  release target locks and resume the owner's held SOL voyage, including
  disconnected viewers. Strategic SOL traffic continues independently.
- Added route, AI, and end-to-end world regression tests. These tests
  have not been executed in the editing environment.


### SpaceNova baseline, cargo hold and equipment locker (2026-11-03)

- Changed catalog ship 1 from placeholder Phoenix to SpaceNova, retaining
  persisted account ship ID 1 and preserving future multi-ship ownership.
- Base SpaceNova now has 300 armor, a 10-point built-in Garnet, a four-tonne
  cargo hold and original Forward-1/missile/drive system metadata.
- Added Beryl (15) and Sapphire (20) named upgrades; single SpaceNova
  beams replace rather than stack damage, while existing SpaceNova
  multi-slot ships retain additive equipment calculations.
- Added /equipment authenticated equipment/loadout screen, account-owned
  equip/unequip forms, and persistent C-1/C-2 selection applied to the
  next cockpit session.
- Added fixed-catalog cargo commodity storage to the existing
  inventory JSON with row-locked capacity-constrained transfers.
- Added non-suicidal Scow survival transitions: evade at 80% hull and
  surrender at 35%; accept surrender is ownership checked and resumes
  the suspended course; surrendered ships are protected from shots.
- Added unit and integration tests for baseline stats, owned inventory,
  equipment transfers, configuration activation, surrender and security.
- Directional shield physics, real cargo trading, surrender payout,
  loot reconciliation and live-session refitting are not implemented.
- Elixir/Mix tests and physical headset runs not executable in the
  editing environment.


### Active ship configuration join correction (2026-11-03)

- Phoenix WorldChannel now reads the persisted active C-1/C-2 choice
  before both player_status/2 and World.connect/3. Previously it always
  supplied configuration 1 and ignored the shipyard's activated layout.
- Updated legacy player-combat and ship-catalog assertions from
  Phoenix 4,000 / 40 to SpaceNova 300 / Garnet 10, including the Dart
  shield/hull split on a successful starter laser hit.
- Added channel regression for genuinely spawning with Beryl 15 in
  configuration 2 after a server-owned activation.
- Hotbar retains stable pulse_emitter and x1_laser identifiers, but its
  visible label no longer falsely says Garnet when Beryl or Sapphire is
  equipped.
- Elixir/Mix tests remain unrun in the editing environment.


### SpaceNova post-test regression cleanup (2026-11-03)

- Updated the two remaining Core.WorldTest Phoenix/40-damage expectations
  to actual SpaceNova Garnet 10-damage combat: 6 shield + 4 hull damage
  per hit against the legacy Dart, and 108/237 after the second shot.
- Fixed the client entity spawn object assigning `angle` twice.
  Initial orientation now uses the server-provided numeric heading
  with route bearing as a visual fallback, while keeping
  `navigationAngle` as a separate presentation field.
- The 2026-11-03 workstation log reported Core.WorldTest 35/37 passed,
  204/204 Node tests passed, equipment controller 5/5 passed,
  world channel 21/21 passed, and successful assets.build (with
  duplicate-key warning). These changes target the two remaining
  failures and that build warning; retesting is required.

- Corrected SOL zone-boundary quadratic roots to divide scalar numerators
  instead of single-element tuples; existing TerritoryTest crossing cases
  exercise this real runtime-error path.
- Grouped default-argument declarations in Factions.patrol_directive/2
  and Security.assess/2; removed an unused collision binding and an
  unused equipment-controller test variable. The MapServer handle_call/3
  grouping warning remains and does not by itself imply a test failure.

### Mix precommit callback grouping (2026-11-03)

- Reordered only the two private laser-burst helper functions below the contiguous `handle_call/3` callback clauses in `Core.World.MapServer`. This removes Elixir's callback-clause grouping warning under `--warnings-as-errors` without changing gameplay, calculations, or routing. Mix verification remains required on the workstation.

### Deterministic courier test and clean helmet test teardown (2026-11-03)

- Fixed the Earth→Venus courier close-pass test's unit conversion:
  `Traffic.advance/2` uses milliseconds, while SOL cruise speed is
  in game-km/second. The test had accidentally multiplied its player's
  journey distance by 1,000, causing the arrival guard to suppress the
  encounter. The actual simulated ships pass about 2,708 game-km apart,
  within the 650,000 game-km encounter radius; production traffic and
  encounter behavior remain unchanged.
- Replaced deprecated literal-charlist syntax in HelmetNetwork tests with
  `~c""`, and avoided floating-point signed-zero pattern warnings in
  the world volume test.
- Synchronized HelmetChannel test socket shutdown/revocation before the
  Ecto SQL sandbox owner exits. This addresses the observed intermittent
  HelmetManager post-test database disconnect and uses the previously
  unused remembered helmet channel reference.
- No combat, merchant AI, shield, equipment, or flight behavior changed.
  Mix verification still required on the workstation.

### SOL vessel identity and combat state reconciliation (2026-11-03)

- SOL Traffic now owns hull, shields, survival state and settlement history
  for its physical, voyage-identified merchants and other encounter ships.
- Navigation reserves a physical vessel for one tactical encounter at a
  time and checks the strategic voyage identity before spawning a map NPC.
- Tactical map actors inherit existing damage. Their server-verified exit
  reports drive one-time Traffic settlement on victory, surrender, retreat,
  defeat and autonomous lane escape.
- Destroyed vessels remain non-travelling tombstones; surrendered vessels
  are disabled and no cargo is granted or reset by finishing combat.
- Procedural TTL and strategic voyage transitions are suspended at the
  boundary for actively claimed vessels to avoid ghost/duplicate ships.
- Added pure Traffic, Navigation and world integration regression cases.
  Database durability and shared-instance multiplayer combat remain TODO.
- Changes have not been executed with Mix in this editing environment.

## 2026-11-06 — Unified GitHub releases (implementation; deployment unverified)

- Aligned the umbrella release version to 0.3.1, the existing Tauri client version. Subsequent release bumps edit only root `mix.exs`.
- Added a version-generation helper for Windows/Linux build-time Tauri, Cargo and npm metadata, with offline regression tests.
- Extended the Linux `scripts/spacenova` menu with a unified server and signed desktop release command.
- Expanded the signed GitHub Actions release to validate Elixir and JavaScript suites, build an Ubuntu OTP server archive, package stable-name Windows/Linux installers, generate checksums and publish a complete release after signing.
- Added an OTP database-migration entry point, release validation CI and the release runbook. Publication, EC2 deployment and device smoke tests have not been performed.

### Local server diagnostic packaging correction (2026-11-06)

- Replaced the blanket refusal to build when workstation development TLS keys exist with an isolated `git archive HEAD` production build.
- The archive uses only committed source, excludes ignored/untracked local credentials, validates Phoenix digested assets and the OTP bundle, and leaves workstation TLS files untouched.
- Automated workflow syntax validation is provided; local production packaging still requires manual execution on Pop!_OS and has not been independently verified here.

### Restore existing EC2 Caddy proxy topology (2026-11-06)

- Reconciled the release's production runtime with the verified existing EC2 architecture: Caddy public TLS on 443 → loopback Phoenix HTTP on 4000; explicit `SPACENOVA_PROXY_MODE=true` opt-in retains optional direct Phoenix TLS.
- Updated SSL forwarded-protocol handling for trusted Caddy connections and preserved HSTS; no direct internet listener is opened by the proxied Phoenix endpoint.
- Fixed the Tauri launcher default to `https://spacenova.info`, migrated saved `:4000` production origin, retained local port-4000 development and optional direct-TLS mode, and expanded launcher regression coverage.
- Replaced obsolete port-4000-only deployment guidance. No EC2 runtime or Caddy service was changed by the repository commit; production needs a newly built server archive.

### Pilot registration verification recovery (2026-11-06)

- New registration email tokens are securely random, SHA-256 digested at rest, expire after 24 hours and are single-use.
- Opening a verification link no longer activates accounts. Activation requires CSRF-protected confirmation POST.
- Added generic resend recovery page with 60-second/5-per-day per-account throttle; failing email sends no longer leave pilots without a recovery interface.
- Existing verified accounts are unaffected. Old unverified verification links without expiry must be resent.
- Added targeted GitHub Actions account/controller tests. Production email remains disabled until configured.

### Optional production SMTP mail transport — 2026-11-06

- Added gen_smtp as Swoosh's SMTP dependency, supporting authenticated TLS-only SMTP on ports 587/465/2525 with certificate and hostname validation.
- Retained Resend API delivery as an alternative; missing or incomplete provider credentials fail closed.
- Added independent SPACENOVA_REGISTRATION_OPEN flag to keep public signup disabled while testing delivery.
- Added operator-only SpaceNova.Email.Probe.send_test/1 and tests; no email admin HTTP route or automatic production deployment.


### 2026-11-20 — SOL environment regions (Stage 1)
- Added read-only, server-position-derived environment profiles for sparse
  open space, asteroid belt, Earth orbital debris, and a fictional ion storm.
- Atlas overlays are anchored to the same server-provided compressed-game-km
  geometry as Navigation. No new navigable targets, combat authority,
  collisions, environmental damage, economy changes, or dependencies.
- Added Core region classification and Node Atlas overlay regression tests.
- Tests have not been executed locally in this GitHub editing environment.

### 2026-11-20 — SOL environment scenery (Stage 2)
- Added deterministic instanced local rocks, orbital debris and plasma scenery
  to the shared desktop/SBS Three.js scene; no collision or damage logic.
- Sparse open space and denser belt regions are driven by the server-provided
  profile; spatial-cell coordinates remain stable across Atlas toggles.
- Added Node tests for density, stability, locality and invalid input.
- Laptop/phone visual verification and full test suites remain outstanding.

- HMD scenery parity: restricted helmet feed now carries only the validated
  environmental profile, with no cargo or strategic contacts. Added phone-side
  validation and CI coverage for all new environmental components.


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
