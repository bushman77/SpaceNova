# SpaceNova — Planetary civilization

**Revision:** 0.1 · 2026-12-04
**Status:** Owner agreed to integrate planetary civilization into the SOL narrative and requested repository documentation changes. Detailed settlement names, roster, placement and mechanics below are design proposals; no runtime activation or production commissioning.

## Principles

The universe exists independently of the player. Settlements are not quest props. Each has a geographic reason to exist, history, jurisdiction, ordinary economic activity, dependencies, transport links, permanent inhabitants and services. Shared world state is independent of individual quest progression. Avoid indiscriminate placement of buildings, NPCs, missions and resources.

Earth is the first playable surface civilization, not a template that makes all planets identical. The accepted 500-year interstellar history and independent planetary authorities remain intact. Earth is a major population, scientific, manufacturing, commercial and administrative hub, not a universal sovereign. Distinguish geographic anchors from fictional future political institutions; do not assume present borders or buildings remain unchanged.

## Geographic and content hierarchy

System → body → geographic region → settlement → facility → persistent NPC or interactive object. Use stable authored IDs tied to canonical SurfaceCoordinates addresses, independent of terrain LOD, render tile identity, display names and quest steps. A settlement record should declare jurisdiction, function, economic inputs/outputs, access routes, terrain revision/placement constraints, facility and NPC references. Facilities declare purpose, public/restricted access, geometry/collision descriptors, and interaction anchors. Persistent NPCs retain stable home, role, and baseline availability; personal quest state changes eligible dialogue, not placement.

Only approved content anchors become shared interactive locations. Procedural visual scenery is not a license to invent jurisdiction, quest actors or physical resources. Maintain sparse on-demand world data and bounded simulation; no process or row per potential terrain cell.

## Transport and safety

Preserve existing orbital collision and ship berth state. Surface transport uses authorized shuttle endpoints; regional transport is a separate future capability with legitimate routes and return access. Do not require crossing continents or oceans on foot. Distinguish global visual terrain from verified collision-quality, water-classified and traversable coverage. Validate roads, slopes, ground support and collision before placing mandatory quest contacts. No mandatory quest may depend on uncommissioned routes, unavailable terrain, or unaffordable return travel.

## Authoring checklist

1. Explain why the location exists, who operates it, what it supplies and what it needs.
2. Select and verify the geographic anchor and safe footprint; retain existing canonical IDs.
3. Define persistent facilities, contact identity, legitimate jurisdiction and transport links.
4. Define ordinary NPC services independently of story offers.
5. Establish narrative evidence provenance; do not let a local contact know facts outside their authority.
6. Specify server-authoritative access, interaction, persistence, retries and multiplayer isolation before implementation.
7. Verify terrain, route, collision, native/SBS presentation and return path before enabling required objectives.

## First milestone

See [Earth](planets/earth/README.md), [settlements](planets/earth/SETTLEMENTS.md), [Continental Gateway](planets/earth/CONTINENTAL_GATEWAY.md) and [Supply Line](01-sol/03-supply-line.md). Implement a compact existing-arrival settlement vertical slice, not the entire planet. Ottawa remains a separate candidate capital-city milestone in [PLANETARY_ENVIRONMENT.md](PLANETARY_ENVIRONMENT.md); no new city route is implied. Preserve First Run, Leaked Routes and Following the Money, including all existing IDs, receipts and evidence. Keep the sole mandatory withdrawal in Chapter 4 and interstellar clearance in Chapter 5.

Follow [LORE.md](LORE.md), [FACTIONS.md](FACTIONS.md), [CHARACTERS.md](CHARACTERS.md), [MISSION_DESIGN.md](MISSION_DESIGN.md), [PLANETARY_TRANSIT.md](PLANETARY_TRANSIT.md), [PLANETARY_ENVIRONMENT.md](PLANETARY_ENVIRONMENT.md) and [QUEST_PERSISTENCE.md](QUEST_PERSISTENCE.md). This is a design-only revision.

## 2026-12-04 — Catalogue foundation (development branch)

Core.Universe.SurfaceSettlements now defines a read-only proposed settlement catalogue and the three initial facility IDs. The settlement anchor is resolved from SurfaceRegions, not duplicated. Facility placements are nil; intended access does not authorize entry or service use. The terminal references the existing Earth Shuttle Attendant (`return_shuttle`), and the freight inspector is only a proposed contact ID. No new runtime route, NPC, structure, collision or story objective is activated. Four focused tests authored; execution and Mix precommit pending on the developer machine.
