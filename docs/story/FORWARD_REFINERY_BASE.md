# SpaceNova — Forward refinery base

**Revision:** 0.1 · 2026-12-03  
**Status:** Earth-first interior implementation; local compilation and gameplay verification pending. Mercury and Green Starbase retain their existing geometry for this milestone.

> **Later implementation update — 2026-12-03:** The Earth Transit Desk now offers free direct passenger boarding to the outdoor arrival site, with return at the surface attendant. The physical shuttle bay remains decorative.

Related: [Planetary transit](PLANETARY_TRANSIT.md), [Research and technology](RESEARCH_AND_TECHNOLOGY.md), [Quest engine](QUEST_ENGINE.md).

## Purpose

A compact industrial orbital installation, distinct from Green Starbase's public concourse. It provides a recognizable docking arrival, processing and cargo areas, operations and a future passenger shuttle bay. It does not inherit commercial kiosk authority. The personal ship remains in orbit; no taxi boarding or planetary landing is enabled here.

## Layout

    Main hangar (arrival + existing Earth Transit Desk)
                     |
             Industrial corridor
           /                     \
    Operations control         Cargo control
           \                     /
             Industrial corridor
           /                     \
    Processing deck            Transit office
           \                     /
                 Shuttle bay

Server-owned X/Z rectangles, including doorway apertures, are in Core.World.StationInterior.rooms/1. The initial pose (0,43) and Earth Transit Desk (14,30) stay in the main hangar. The outer hull, berth mechanics, planetary exclusion sphere and ship launch rules are untouched. Green Starbase and Mercury use their existing layout. No changes to Orin Dask or the campaign.

Main rooms (inclusive coordinate bounds, X then Z):
- main_hangar: -25..25, -35..60
- industrial_spine: -8..8, -101..-35
- operations_control: -36..-10, -65..-40
- cargo_control: 10..36, -65..-40
- processing_deck: -36..-10, -96..-71
- transit_office: 10..36, -96..-71
- shuttle_bay: -22..22, -126..-103

Passages connect the spine to each side room and to the shuttle bay. No traversable shortcut through the walls. Room names are derived from position by the server. The same canonical station identity selects saved-position validation; an old Earth pose outside the new footprint or with an incompatible room ID is discarded, restoring the pilot at the valid default hangar spawn while preserving the docked ship. No database migration.

## Visual implementation

The existing interior rendering class shares its attendant rendering and remote-pilot support with a separate forward_refinery_art.mjs builder. The desktop stereo renderer chooses the industrial scene for Earth using the authenticated dock identity, disposing the previous scene resources and resetting its camera interpolation when switching station. The industrial builder partitions the room union into nonoverlapping floor strips and perimeter walls, leaving real doorway openings. A JS test compares the mirrored layout rectangles to the Elixir source; any divergence must fail the repository suite.

Gray steel, compact ceiling, yellow hazard stripes, blue-white industrial lighting, pipes, processing vessels, cargo stacks, control screens, signs and a closed shuttle bay distinguish this scene from the green commercial interior. Machinery is outside the walkable footprint behind protective windows. The transit contact remains in the arrival hangar for convenience. Other rooms are scenery; no new NPC, machinery simulation, inventory service, cargo mechanics or shuttle trip is activated.

## Verification and subsequent work

Two additional Core tests: station-specific room transitions, walls and saved poses; Earth docking, walking to the transit contact, crossing into the shuttle bay and launch. Three JS tests: station selection, server/client rectangle parity, floor/perimeter and door consistency. Existing tests are preserved. Mix is unavailable in the editing environment; no automated execution, rendering capture or manual verification claimed. Run full umbrella tests and the web/native client suites, then build/relaunch the Tauri client. Walk all Earth rooms, try walls/doorways, reconnect from inside, launch and visit Green Starbase/Mercury to check no stale scene or roster. Desktop is the immediate target; paired SBS LAN relay currently omits some station identity/pose fields and needs independent review before claiming headset compatibility.

After the owner playtest, migrate Mercury to this archetype with explicit legacy-pose and NPC/quest compatibility checks. Add per-body dressing, working transport and machinery only through separate milestones. Existing walk speed remains unchanged; character prediction and sprinting remain independent engine work.
