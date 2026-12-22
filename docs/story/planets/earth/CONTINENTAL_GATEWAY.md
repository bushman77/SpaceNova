# Continental Gateway — Earth arrival settlement

**Development update · December 22, 2026.** The Earth Shuttle Attendant works inside the Shuttle Terminal, the Yard Supervisor inside the Freight Depot, Anika Rao inside the Research Facility and Elias Mercer inside the Inspection Office. Their south-facing entrances stay open on the commissioned revision. [Training jobs and controls](../../../GROUNDSIDE_FIRST_CRAFT.md) cover tool checks and mining. The later investigation and Supply Line are future work. The December 4 design and earlier implementation notes below are historical.

## Identity and history

A civilian highland transportation settlement near the existing 45° N, 110° W arrival anchor. It grew around the surface-to-orbit passenger and cargo link during humanity's established interstellar era; precise founding date and historical details remain open. Earth's existing territorial faction provides jurisdiction, while a local civilian administration operates the settlement. It is not a headquarters of the conspiracy. Its ordinary business explains why independent records are kept here.

The settlement receives imported components and supplies via orbital infrastructure, inspects and distributes consignments, and sends outbound cargo from regional industry. It needs food, water, power, maintenance, local roads and reliable transport; those dependencies guide future content, not new economy mechanics in this milestone.

## Location and transport

Existing route: Earth Forward Refinery (`sol:base:earth`) → passenger shuttle (`sol.earth.surface_taxi`) → arrival region (`sol:surface:earth:arrival_site`). Preserve these IDs and the parked personal ship. Proposed settlement ID: `sol:surface:earth:continental_gateway`; proposed facility/contact IDs extend this prefix, e.g. `:freight_office` and `:npc:elias_mercer`. Do not rename or migrate existing arrival or attendant identities. Reuse the current transit attendant if already defined; inspect its canonical identity before adding or naming a new one.

## Facilities

| Facility | Ordinary purpose | Delivery |
| --- | --- | --- |
| Shuttle terminal | Passenger arrivals, departures and return assistance | Initial |
| Freight depot | Cargo receipt, staging and distribution | Initial |
| Freight inspection office | Independent declarations and handling records | Initial |
| Central concourse | Public circulation and gathering | Later |
| Commercial district | Supplies, commerce and local contracts | Later |
| Residential district | Housing and ordinary civilian life | Later |
| Research annex | Technical analysis and research | Later |

Place the initial three facilities within verified safe walking reach of the arrival pad; exact coordinates and footprints require DEM, grade, water, collision and route checks. Keep freight and pedestrian circulation legible. Do not place buildings on unverified coarse global relief. No mandatory long-distance travel or new cargo simulation.

## Persistent characters (proposed)

| Name | Occupation | Role |
| --- | --- | --- |
| Lena Ward | Transit administrator | Candidate only; preserve any established attendant identity |
| Elias Mercer | Freight inspector | Independent records, Supply Line M1 |
| Anika Rao | Research engineer | Future research |
| Tomas Hale | Logistics coordinator | Future freight contracts |
| Miriam Chen | Settlement administrator | Future local affairs |
| Darius Holt | Expedition coordinator | Future exploration |

Only the transit role and freight inspector are needed initially. Names are provisional, not active roster entries. NPCs remain in their established locations after quests; ordinary services and per-pilot dialogue follow the shared character contract.

## Story connection

In Chapter 3, Juno sends the pilot to Elias to check an independently retained Earth-origin consignment declaration associated with Tarek's contractor registry. The contractor's Earth administrative presence is a proposed commercial relationship, not evidence of guilt. Elias certifies a matching declared consignment reference and inconsistent handling requirements; he cannot verify actual belt/Jovian movement, actual military contents, purchaser identity or final destination. Mara assesses equipment classes and the later space observations establish the physical freight facts. No mandatory combat or antagonist revelation here.

See [Supply Line](../../01-sol/03-supply-line.md). Commission safe return travel, persistent surface contacts, server-authoritative proximity and interaction, and reconnect/death recovery before enabling the mandatory quest. Do not alter the earlier chapters or their rewards.

## Catalogue foundation — 2026-12-04

The inspected source already defines `return_shuttle` as Earth Shuttle Attendant, at the existing arrival pad. Retain that identity; Lena Ward is not instantiated or substituted. Core.Universe.SurfaceSettlements references that contact and the existing arrival region and route. The three initial facility records have no surveyed placements. Elias Mercer remains proposed; no quest interaction is live. Focused tests authored, not executed here.

## Candidate footprint survey — 2026-12-04

The first bounded diagnostic surveys use the current Earth arrival terrain, its 10 m triangular grid and local metre coordinates (north is negative Z). Candidate rectangles: terminal X -60..-20, Z -50..-20; depot X 20..60, Z -50..-10; inspection office X 20..50, Z 20..50. Central |X| < 20 m is kept clear for the existing shuttle and passenger approach. These are proposed building footprints, not a replacement for the existing shuttle pad. Provisional survey criteria: maximum triangle gradient 10%, total relief 1 m. Reports identify terrain source and fingerprint; even a passing survey does not approve placement, water classification, obstacle clearance, walking routes, geometry or foundations. Run `Core.World.EarthSettlementSurvey.report()` locally and review results before construction. Five tests authored, execution pending.

## Owner survey verification — 2026-12-04

Local imported DEM fingerprint adfd4aad60c5cb8d5f368a77c4454268ec8ef44ca9f7b382b03fa5246726664f; all three candidates passed with zero relative relief and grade (20, 25, 16 vertices). Procedural baseline also passed. The graded pad is intentionally flat. No permanent placement or pedestrian/obstacle clearance approved. Imported compilation revealed an unreachable fallback warning; build-specific source selection correction authored, pending verification on both terrain configurations.

## Revised structure preview — 2026-12-04

The rendered shuttle pad is 84 × 84 m, extending to X/Z ±42 m. The earlier survey rectangles overlap its perimeter, so they are superseded by terminal X -70..-50, Z -20..20; depot X 50..70, Z -60..-20; office X 50..70, Z 20..50. All remain in the graded area, outside the concrete pad and inside the existing tree exclusion. The new rectangles are not yet owner surveyed. Proposed wall thickness 0.4 m; heights 6, 9 and 5 m respectively; terminal east entrance and office west entrance each 4 m wide, depot closed. Pure preview geometry and conservative swept collision tests do not activate structures. The current arrival room, pad, shuttle attendant and saved poses remain unchanged. Before activating, synchronize geometry and collision across native desktop/SBS and server, and provide safe recovery for saved positions conflicting with newly introduced walls or restricted space. No mandatory quest enabled.

## Development commissioning — 2026-12-04

Owner verified the revised geometry with imported DEM and 718 passing Elixir tests. A private development-only opt-in (`SPACENOVA_EARTH_STRUCTURES=1`) builds surveyed structures at Core startup. Existing walking substeps use the same wall rectangles emitted as public render boxes; overhead roofs are visual only. The closed depot cannot be occupied on saved-position recovery; invalid legacy wall/depot positions return to the existing arrival pad without changing the parked ship. Public buildings remain unfurnished. Matching current desktop and SBS client builds are required before enabling; older clients may not render the walls. No production activation or story advancement. Tests authored, actual runtime and manual validation pending.

## Scale correction and collision follow-up — 2026-12-04

Owner saw initial buildings but reported inadequate height and apparent pass-through. The existing avatar presentation uses ~8.5-unit characters and 7.35-unit eye height above terrain; provisional structure heights revised to terminal 18, depot 24, office 16, openings 6 wide and wall clearance 1.5. Footprints unchanged. Test commissioned walking through the actual station step path, recover conflicting surface poses before movement, and avoid camera smoothing through walls. Exact runtime collision report still requires verification against authoritative coordinates. No changes to ship berth, quest state, NPCs or production enablement.

## Exterior detailing — 2026-12-04

Owner reports the revised structures look good in SBS. The first exterior pass distinguishes the terminal, restricted depot and inspection office using their canonical facility IDs, practical colored cladding, wall seams, opaque glazing-style panels and pad-facing signs derived from existing commissioned wall boxes. Collision and doorway geometry remain unchanged. No real window apertures, ground props, furnishings or Elias Mercer spawn yet. Chapter 3 remains gated by the implementation and playtest of Following the Money. Native and phone rebuild required for the new public facility identity field; verification pending.

## Site approaches — 2026-12-04

First ground treatment connects actual public terminal/office wall gaps to the existing pad edge (X ±42), using low-profile paving and colored guide markings. The closed freight depot receives only a restricted marked apron, not a new entry. All details derive from commissioned facility geometry and remain within the graded terrain. No collision, route permissions, transport changes or quest activation. Solid furniture, genuine openings, NPCs and interior layout are later milestones. Owner reports prior automated tests passed; new local verification pending.

## Inspection office interior — 2026-12-04

Owner reports the site approach tests pass. First commissioned furniture is a reception counter X 60..63 Z 24..31 and records workstation X 60..64 Z 40..44; the west door and central Z=35 aisle remain clear. Server swept collision and saved-pose recovery include these footprints, and the existing shared box stream carries the counter/workstation kinds. Client-only floors, guide marks, overhead strips and terminal details stay within the geometry contract. The staff-side approach at X=66 Z=28 is a candidate interaction point, not an NPC spawn or quest trigger. Chapter 3 remains design only. Matching updated client and local manual/automated verification required.

## Freight depot shutter — 2026-12-04

The depot receives a visible sealed loading bay on its pad-facing wall: segmented cargo shutter, reinforced frame, amber trim and closed indicator. This is exterior art only, with the existing solid wall and restricted access preserved. No new transport or quest functionality. Local rendering verification pending.

## Proposed environmental safety — 2026-12-04

Treat the developed public arrival site as a protected starting location during initial commissioning; environmental dangers belong in the surrounding wilderness and later authored hazardous regions. Preserve the free return shuttle and the mandatory Chapter 3 inspection-office route. See [planetary environment danger proposal](../../PLANETARY_ENVIRONMENT.md#proposed-planetary-danger-model--2026-12-04). This does not create a runtime safe-zone or hazards.

## Atlas navigation

Continental Gateway is marked on the continuous Earth atlas only when its commissioned public geometry is present. At close scale the map draws actual facility footprints and identifies public and restricted facilities. No new settlement, route or quest unlock; geographic projection remains approximate and global overview is not playable terrain. Local verification pending.

## Realism pass 1 — landing pad implementation — 2026-12-05

First art slice implemented on `bushman77/continental-gateway-art-pass`. The arrival pad keeps its 84 × 84 footprint, 0.12 slab thickness, authoritative terrain elevation, server descriptors, entrances, furniture, shuttle interaction area and clear return route; only the surface treatment changed. New detail is flush decal work derived deterministically from the pad constants: slab seams, painted perimeter, directional guidance to both public building approaches, passenger safety markings, painted settlement designation, an asphalt freight service lane meeting the existing restricted apron, and low-profile edge markers, all within 0.19 units of relief. The existing site approaches and restricted apron now resolve to the same architectural concrete and asphalt surfaces. No facility ID, collision shape, route permission, terrain sample, avatar scale, NPC, mission or solid prop was touched, and no production feature was enabled. Corrugated iron and the utility box are prepared by the asset pipeline but deliberately unplaced. See [Earth architectural material setup](../../EARTH_ARCHITECTURE.md) for the pipeline and for the exact verification status: automated JS and Python suites were executed, while Blender conversion, Mix tasks, server commissioning and all rendering and performance checks remain pending on the owner's machine. Stopped for owner visual review before the building exterior pass.

## Exterior utility detail — 2026-12-05

Each of the three facilities now carries one exterior electrical control panel, mounted on a service wall derived from its commissioned geometry: the shuttle terminal on its north flank 5 units in from the pad-facing corner, the freight depot on its pad-facing loading wall clear of the sealed shutter, and the inspection office on its north flank 5 units in from the pad-facing corner. Neither public entrance face is used and every panel stays well clear of its door gap. Placement is decorative only: each panel's footprint lies wholly inside the band the server already keeps clear around that wall, so no authoritative collision changed, no route narrowed and no facility ID, entrance, furniture or quest state was touched. Scale, mounting height and orientation are identical across all three. The panel is the prepared utility_box_01 asset, with simple stand-in geometry when the asset pack carries no model. See [Earth architectural material setup](../../EARTH_ARCHITECTURE.md) for exact coordinates and verification status.
