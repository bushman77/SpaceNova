# Groundside — first gathering and crafting slice

**Direction accepted December 15, 2026.** This is the first gameplay milestone, not a claim of implementation. Exact items, recipes and balance below are proposals.

## Opening

New pilots start at Earth's Continental Gateway with ordinary clothing, an empty personal inventory, zero credits and no usable tools or protective equipment. The tutorial teaches gathering and crafting, not a public-locker handout of a finished cutter or suit. The starting area must be safe without protective equipment. The grounded, non-airworthy starter craft is the later recovery goal: survey its dead drive, research and fabricate the required component, fit it and earn lift-off. The existing orbital berth and starter flight equipment are transitional, not the intended starting state.

The separate chapter `sol.groundside` precedes the original First Run (`prologue`). Preserve existing pilots, ships, saved locations, inventories, story identifiers, progress and reward receipts. The old locker sequence in [Groundside](story/01-sol/00-groundside.md) and [prologue revision](story/PROLOGUE_EARTH_START.md) is superseded. Do not implement it. Review full chapter steps and existing 1–10 persistence constraint before expanding.

## First playable milestone

Use a small verified area of the commissioned Earth surface. No new zone, tool, machine, paid travel or land claim is required.

Proposed initial content:

| Item | Acquisition |
| --- | --- |
| Loose stone | Hand-gathered at a validated node |
| Plant fibre | Hand-gathered at a validated node |
| Branch | Hand-gathered at a validated node |
| Hand pick | Personal crafting: 2 stone + 2 fibre + 1 branch |

Names, quantities, mass/volume and stack limits are provisional. This is elementary hand-work taught by the tutorial, not advanced research or a universal XP gate.

1. Accept the opening assignment from an authorized local contact. Learn movement and inventory.
2. Gather basic materials by hand at nearby resource nodes.
3. Open personal crafting, select the hand pick recipe, and craft it.
4. Server-confirmed craft completes the first slice. The next increment teaches equipping and using the tool on harder deposits; do not enable that objective before it works.

## Implementation and acceptance

Reuse the Core inventory/capability contracts, SpaceNova industrial inventory persistence, authenticated World session, compiled surface and native inventory UI. Define server-owned item and recipe records, validate resource node identity and authoritative surface proximity, grant only valid gathered resources, and consume recipe inputs and insert output atomically. No client-supplied yield, item output, progress or inventory ownership. Requests must be idempotent; reject distant, unavailable, disconnected, insufficient-input and over-capacity actions without partial effects. Refresh authoritative inventory and record objective completion only after success. No offline gathering. Tutorial materials must be reacquirable without a permanent soft lock.

Regression checks: successful gather/craft; invalid distance and node; full storage; insufficient input; duplicate and concurrent requests; reconnect persistence; two-pilot isolation. Manual acceptance: a new pilot crafts the first tool from empty inventory entirely in the actual client and reconnects with the tool intact.

## Later increments

Tool-based extraction → basic wearable crafting/equipping → territorial claims and starter construction → refining → drive discovery, research, fabrication, fitting and first flight. Claims and permanent bases must not be mandatory until land rules, contention and recovery are reviewed; keep a public-facility path available. No finished tutorial equipment rewards, universal character levels or offline mining. Ownership/use remain distinct from repair and manufacture knowledge.

Open: exact recipes, resource replenishment, NPC dialogue, full chapter pacing, death, land ownership and final balancing. The approved direction does not approve those detailed mechanics yet.
