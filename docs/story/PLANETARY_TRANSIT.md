# SpaceNova — Orbital forward bases and planetary transit

**Revision:** 0.2 · 2026-12-03  
**Status:** Owner-approved direction: dock personal ships at orbital forward mining bases, take a dedicated taxi to accessible planetary surfaces, and retain fatal personal-ship planetary collision. Detailed mechanics below are proposed. Earth selected as first surface gateway by owner on 2026-12-03. Earth berth and read-only transit desk implemented in code; no surface region or actual passenger transfer activated.

> **Later implementation update — 2026-12-03:** The first development shuttle is implemented in code: direct free outbound/return transfer, one active playable avatar, separate versioned surface pose within the existing berth checkpoint, and a 16 km square flat outdoor arrival region with local tile pooling. No full spherical terrain streaming, transit phase/cinematic, new migration or production commissioning. The earlier plan below is retained as design context; the latest milestone supersedes statements that boarding is unavailable. See ROADMAP.md for remaining gates and limitations.

Related: [Research and technology](RESEARCH_AND_TECHNOLOGY.md), [Quest engine](QUEST_ENGINE.md), [World events](WORLD_EVENTS.md), [Lore](LORE.md).

## 1. Preserve the spaceflight rules

The orbital simulation remains distinct from planetary ground regions. A personal ship must never enter the existing planet exclusion sphere alive simply because its pilot purchased a ticket, researched a technology or is on a mission.

Current source contracts:
- Core.Universe.Stations defines canonical forward base identities, with Mercury and Earth berths open among planetary forward bases. Other bases retain their collision hulls.
- Core.World.ForwardBaseDocking defines the server-side berth envelope, safe stationary hold and outward release pose. Core.World.MapServer uses a five-second automatic docking hold.
- Core.World.PlanetaryCollision.resolve/3 applies fatal swept sphere intersection to personal ship movement regardless of shields; MapServer applies it after manual thrust or autopilot movement. Existing warnings, station impact damage, destruction and respawn behavior stay intact.
- SpaceNova.World checkpoints docking state. Mercury currently has operations attendant Orin Dask and shared interior geometry but no ordinary repair/trade/outfitting authority. A taxi desk is a new, independent service, not a broad grant of Green Starbase services.

Do not change planetary radii, collision precedence, damage, safe berth geometry, launch direction or existing campaign travel clearance. Do not insert a taxi as an immune ordinary flight entity or toggle a collision exemption on a personal spacecraft. An initial taxi is an abstract, server-authorized passenger transport between two approved endpoints. Any descent cinematic is presentation only, not a physics shortcut or client authorization.

## 2. Passenger loop

1. Travel to a permitted orbital region using existing navigation.
2. Fly to its forward base, safely stop and complete existing docking.
3. Walk to a dedicated transportation desk or terminal; inspect local destinations, restrictions, fare and return conditions.
4. Select a permitted landing region and explicitly confirm the trip.
5. Personal ship remains at the same canonical berth with its identity, condition, equipment and cargo unchanged. Pilot leaves the orbital interior and enters a bounded in-transit state.
6. Load a separate ground region and spawn at its authorized arrival pad or protected habitat.
7. Explore, perform missions, gather research evidence and eventually construct authorized bases.
8. Return to a designated surface departure terminal; board the return taxi to the same forward base and resume station walking. Launch the personal ship only through the normal launch path.

Initial trip uses a short transition (optional cinematic); no simulated shuttle flight, schedule or fuel consumption needed. No cross-planet taxi travel in the first slice. Interplanetary travel remains the personal ship's role. Fare is free for the development vertical slice, not a final economic policy. A guaranteed free return in that slice avoids stranding a pilot. Future fare, schedule, cargo capacity, hazardous-goods restrictions and interruptions require review.

## 3. Body capabilities and routes

Separate physical eligibility, station docking, surface content availability, route authorization, and pilot access. A dockable base does not imply an active taxi; a solid surface does not imply a safe or implemented landing site. Neither research nor a valid taxi ticket overrides a physical prohibition.

| Body | Future local passenger service | Initial policy |
| --- | --- | --- |
| Mercury | Orbital mining base to protected surface installation | Deferred; remains dockable |
| Venus | Specialized descent to rated sealed installation | Disabled until appropriate content and capability |
| Earth | Approved ports and settlements | First selected route; uncommissioned pending region and jurisdiction design |
| Mars | Surface settlement or mining district | Disabled until region implemented |
| Moon / Pluto / other solid moons | Body-specific approved landing regions | Disabled until registered region and gateway exist |
| Jupiter, Saturn, Uranus, Neptune | No solid-surface taxi destination | Reject surface routes; future orbital/atmospheric modes separate |

Do not enable berths for every planet in one change. Stations may eventually provide shuttle routes to multiple local landing sites and, separately, nearby moons where supported. Such routes require their own explicit origin/destination definitions and access policies, not automatic inference from a planet name.

Proposed route data (illustrative, not currently executable):
```elixir
%{
  id: "sol.earth.surface_taxi",
  revision: 1,
  origin: "sol:base:earth",
  destination: "sol:surface:earth:arrival_site",
  body: "earth",
  service: "passenger_taxi",
  round_trip: true,
  fare_credits: 0
}
```

The final region identifier, terminal placement, settlement name, equipment requirements and route duration are pending. Catalog validation must check canonical bodies/stations, physical surface capabilities, approved endpoints, return route, service role and references. No arbitrary destinations or user-supplied coordinates. Do not publish a route whose region is unavailable; never sell a ticket for nonexistent content.

## 4. Authoritative ownership and transfer

The planet-scale address and passenger checkpoint contracts are implemented in Core; see [PLANETARY_SURFACES.md](PLANETARY_SURFACES.md). The destination is registered as planned, not playable. No durable writer, runtime lifecycle or boarding authority is active.

A pilot has exactly one active playable location: spacecraft, station interior, in transit, or surface region. The stored ship berth is separate from the pilot's playable location. A surface pilot cannot be treated as a walking avatar at the base just because their ship is docked.

Suggested durable state (schema deferred): pilot and ship identity, origin station and orbital map, target region, route ID/revision, transfer ID, phase, last safe endpoint, authoritative arrival/departure timestamps and receipt if applicable. Do not reuse the existing docked boolean as a complete pilot-location model.

Proposed transition:

    orbital_station -> boarding -> outbound_transit -> surface
    surface -> boarding -> return_transit -> orbital_station

Boarding is a verified, explicit command. Validate authenticated session, alive and owned parked ship, actual station and terminal proximity, idle/no combat navigation, eligible destination, appropriate passenger equipment/permissions and no active trip. For the return, verify surface region and actual departure terminal. Never trust a client-supplied station, ship, body, coordinates, entitlement or arrival acknowledgement. Consume confirmation once with a session-bound expiry; invalidate it on movement away, disconnect or competing action.

Persist trip acceptance and any fare atomically. Use unique logical trip/receipt IDs and serialize competing actions per pilot; audit the existing account and ship lock order before adding transactions. After commit, reconcile the transfer with idempotent simulation commands. Do not treat a database rollback as reversing a simulation side effect. Reserve/revoke the source avatar before activating a destination avatar, and reconcile orphaned runtime entities against the durable trip state after restart. Destination readiness and valid spawn must be checked; a failed arrival retains a recoverable trip or returns the pilot to the last safe endpoint with no additional charge. Client loading completion does not determine location.

While away, forbid launch, undock, flight inputs, ship travel, remote station transactions, remote ship/cargo modifications and NPC interaction through the old avatar, except specifically reviewed remote capabilities. Enforce these checks in shared server authority, not just disabled controls. The pilot's existing ship remains reserved; no duplicate ship spawn, free repairs, cargo cloning, or unauthorized navigation. Preserve the canonical berth across logouts. On reconnect, restore the pilot's actual location or recover the trip, not automatically place the pilot back in the ship or station simply because the ship is docked. Use server-defined recovery policy for surface death, distinct from spacecraft death; do not implement a new death or insurance mechanic implicitly.

## 5. Surface simulation and scripting

Earth now has a separate industrial refinery interior implementation awaiting playtest; see [FORWARD_REFINERY_BASE.md](FORWARD_REFINERY_BASE.md). The shuttle bay is scenery only and boarding remains closed. Mercury retains its legacy interior until reviewed.

Use a reusable character controller for both station and surface walking. A first surface is a bounded terrain region with a protected landing pad/habitat, a departure terminal and one useful interaction. It can be independently supervised and share region definition, collision, avatar movement, server-verified proximity and entity scripting contracts with interiors. Client prediction is visual only; the server authorizes all interactions. Avoid increasing the entire orbital simulation tick rate to compensate for character latency.

A confirmed transfer publishes trusted facts such as passenger_departed and surface_arrived after actual transition; mission, research and NPC script systems may subscribe to them. A proposed ticket is not arrival proof. Do not grant an objective merely because a client loaded the scene. NPCs may expose a taxi offer through the generic entity-driven scripting layer once implemented, but the transit service remains authoritative independently of quests. The initial terminal can use an explicitly authorized service without depending on a new campaign or generic scripting runtime.

Research may unlock passenger equipment, landing-site authorization or construction technology, never a bypass of the personal-ship collision sphere. Early protected taxi arrival can demonstrate surface access without requiring the player to research their own landing craft. More hazardous sites can require appropriate gear; do not introduce survival mechanics until designed.

Cargo logistics for construction are separate from passenger transfer. Personal ship cargo stays in orbit in the first slice. Later cargo shuttle manifests or freight services must conserve inventory and enforce capacity and permissions. No automatic replication of ship inventory into surface storage.

## 6. Delivery sequence and acceptance

| Milestone | Work | Acceptance |
| --- | --- | --- |
| T0 | Design and source audit | Preserve fatal flight rule; document passenger-only transit |
| T1 | Capability and route validation | Pure tests reject undockable, unavailable, giant-body and invalid return routes; no playable route |
| T2 | Durable pilot location, trip lifecycle and authority | Test idempotency, launch denial, simultaneous requests, failure/restart and preserved ship/cargo |
| T3 | Reusable character region and Earth arrival scene | Test collision, valid spawn, movement, proximity and existing station regression |
| T4 | Dedicated terminal and complete free round trip | Desktop playthrough: fly, dock, walk, board, arrive, reconnect, return, launch |
| T5 | Surface mission and research evidence | Only trusted arrival/interaction facts count; campaign progression remains correct |
| Later | Additional docks/routes, freight, base construction | Per-body validation, permissions, economy and manual playthrough |

T1 has begun with Earth docking, transit enquiries and a closed route catalog. Complete the existing quest and new docking regression gate before implementing passenger transfers. Keep other stations closed until their own reviewed content. Do not mix unrelated quest fixes with transit changes.

Critical regressions: unchanged manual and autopilot planetary collision including swept crossings, existing planetary warning and death paths, five-second docking hold, fast station impact damage, safe outward launch, berth persistence, normal station services, rejection of forged and duplicate trip commands, no launch or remote interaction while away, no duplicate pilot/ship/cargo on interruption, reconnect from every durable phase, and safe return to the same orbital berth. Full umbrella and relevant native client tests plus manual round trip required before production enablement.

**Open decisions:** Earth arrival site layout/name, terminal appearance and placement, transition duration, eventual fares and freight, passenger equipment/hazards, surface death recovery, shared-region population and offline operation. None requires weakening the existing planetary death mechanics.

**Implementation status:** Earth dockability and read-only Earth Transit Desk added; Core.Universe.SurfaceTransit provides a planned uncommissioned Earth route and solid-body capability checks. T1 is partial: no implemented surface endpoints, return route validation or commissioning. No boarding or fare commands, durable passenger transfer, surface map, collision changes, migrations, or campaign changes. Three additional Core tests authored and existing station/client tests extended, but no compilation or gameplay verification performed. The first surface route is Earth; Mercury remains dockable.
