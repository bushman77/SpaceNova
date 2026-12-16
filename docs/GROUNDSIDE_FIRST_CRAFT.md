# Groundside — first gathering and crafting slice

**Direction accepted December 15, 2026.** This is the first gameplay milestone, not a claim of implementation. Exact items, recipes and balance below are proposals.

## Opening

New pilots start at Earth's Continental Gateway with ordinary clothing, an empty personal inventory, zero credits and no usable tools or protective equipment. The tutorial teaches gathering and crafting, not a public-locker handout of a finished cutter or suit. The starting area must be safe without protective equipment. The grounded, non-airworthy starter craft is the later recovery goal: survey its dead drive, research and fabricate the required component, fit it and earn lift-off. The existing orbital berth and starter flight equipment are transitional, not the intended starting state.

The separate chapter `sol.groundside` precedes the original First Run (`prologue`). Preserve existing pilots, ships, saved locations, inventories, story identifiers, progress and reward receipts. The old locker sequence in [Groundside](story/01-sol/00-groundside.md) and [prologue revision](story/PROLOGUE_EARTH_START.md) is superseded. Do not implement it. Review full chapter steps and existing 1–10 persistence constraint before expanding.

## First playable milestone

Use a small verified area of the commissioned Earth surface. No new zone, tool, machine, paid travel or land claim is required.

### Tier 1 — Groundside Survival

The Basic Cutter supersedes the provisional hand pick. The following stable content keys are proposed for SpaceNova definitions and AI3D exports. Counts are provisional balancing targets, not an implemented economy.

#### Hand-gatherable nodes

| Item key | Material | World asset key | Small-node yield |
| --- | --- | --- | ---: |
| plant_fibre | Plant fibre | plant_fibre_clump | 2–4 |
| scrap_metal | Scrap metal | scrap_metal_pile | 1–3 |
| granite | Granite | loose_granite | 1–2 |
| polymer_scrap | Polymer scrap | polymer_debris | 1–2 |
| branch | Branch | branch_debris | 1–2 |
| copper_wire | Copper wire | discarded_electronics | 1–2 |
| salvaged_energy_cell | Salvaged energy cell | energy_cell_salvage | 1 |

Small nodes are collectible by hand. Larger or harder deposits are tool-gated later. Each node has its own server-owned finite remaining stock; the listed range is a proposed starting stock for a small node, not a repeatable reward on every click. Exact extraction rate, depletion, regeneration, size tiers, and sharing rules remain to be balanced. Tutorial materials must have a reliable recovery source.

#### Personal crafting

| Output key | Output | Inputs per craft | Category / proposed wearable slot |
| --- | --- | --- | --- |
| basic_power_pack | Basic Power Pack | 3 scrap_metal, 2 copper_wire, 2 salvaged_energy_cell, 2 polymer_scrap | Equipment / power_pack |
| basic_cutter | Basic Cutter | 3 scrap_metal, 2 plant_fibre, 1 polymer_scrap, 1 copper_wire | Tool / held, not wearable |
| fibre_wraps | Fibre Wraps | 4 plant_fibre | Equipment / hands |
| improvised_boots | Improvised Boots | 2 plant_fibre, 1 polymer_scrap | Equipment / feet |
| scrap_vest | Scrap Vest | 5 scrap_metal, 3 plant_fibre | Equipment / body |
| utility_sling | Utility Sling | 3 plant_fibre, 1 branch | Equipment / back |

One output per craft. No bench, research gate or character-level requirement for these introductory recipes. This is deliberately simplified sci-fi salvage assembly, not a real engineering recipe. The cutter is an industrial resource tool, not a weapon. It has no independent energy-cell input: operation draws from a compatible equipped power pack. A crafted but unpowered cutter cannot extract resources. The pack's energy cells are assembly components, not consumable fuel per cut. Operating energy, recharge, durability and extraction capability require implementation and balancing. See [Energy systems](ENERGY_SYSTEMS.md). Basic wearables are work protection, not sealed environmental suits. Granite is initially collectible and later useful for construction and mineral processing, not a required input in these six recipes. Capacity bonuses, protection effects, condition, mass, volume and stack limits remain provisional. Do not make the sling grant capacity until that rule is implemented and tested.

#### First tutorial increment

1. Accept the opening assignment from an authorized local contact. Learn movement and inventory.
2. Gather the five material types needed for the Basic Power Pack and Basic Cutter by hand at nearby nodes. For both recipes combined: 6 scrap metal, 2 plant fibre, 3 polymer scrap, 3 copper wire and 2 salvaged energy cells.
3. Craft the Basic Power Pack and equip it in the dedicated power_pack slot; craft the Basic Cutter. Crafting itself requires no powered equipment.
4. First slice acceptance: both items are crafted through server-confirmed inventory transactions and the pack is equipped. A following verified increment teaches powered cutter extraction, energy consumption and recharging, then wearable crafting. Do not enable the extraction objective before the full power and recovery loop works. Record assembly and successful powered use separately; crafting or equipping alone does not grant advanced research.

#### AI3D asset batch

Generate original reusable GLB assets under the SpaceNova project, using the seven world asset keys above for gathering nodes, and the six crafted-output keys for their item models. These keys are proposed logical bindings, not published asset IDs.

Prioritize plant fibre clump, scrap pile, loose granite, polymer debris, branch debris, discarded electronics, energy cell salvage, Basic Power Pack and Basic Cutter. Fibre Wraps, Improvised Boots, Scrap Vest and Utility Sling follow when wearable model attachment and fitting are ready. Inventory icons may be rendered from the item models; no need to put each inventory stack into the world. Ground props require metre-scale dimensions, ground origin and interaction metadata. The power pack needs a wearable attachment in the power_pack slot, independent of the back/utility-sling slot. The cutter needs a hand-grip anchor and a separate held-item presentation; wearable meshes need a compatible character rig and attachment contract. Use the existing validated asset workflow rather than assuming industrial-placeable equipment metadata fits every category. AI3D owns visual assets; SpaceNova owns yields, inventory, recipes, eligibility and game effects. No asset generation or publishing is performed by this specification.

## Implementation and acceptance

Reuse the Core inventory/capability contracts, SpaceNova industrial inventory persistence, authenticated World session, compiled surface and native inventory UI. Define server-owned item and recipe records, validate resource node identity and authoritative surface proximity, grant only valid gathered resources, and consume recipe inputs and insert output atomically. No client-supplied yield, item output, progress or inventory ownership. Requests must be idempotent; reject distant, unavailable, disconnected, insufficient-input and over-capacity actions without partial effects. Refresh authoritative inventory and record objective completion only after success. No offline gathering. Tutorial materials must be reacquirable without a permanent soft lock.

Regression checks: successful gather/craft; invalid distance and node; full storage; insufficient input; duplicate and concurrent requests; reconnect persistence; two-pilot isolation. Manual acceptance: a new pilot crafts the pack and cutter from empty inventory entirely in the actual client, equips the pack and reconnects with both intact. The next slice must verify that a depleted or absent pack prevents powered extraction, successful extraction consumes energy exactly once, and a player can recharge or recover without being stranded.

## Later increments

Tool-based extraction → basic wearable crafting/equipping → territorial claims and starter construction → refining → drive discovery, research, fabrication, fitting and first flight. Claims and permanent bases must not be mandatory until land rules, contention and recovery are reviewed; keep a public-facility path available. No finished tutorial equipment rewards, universal character levels or offline mining. Ownership/use remain distinct from repair and manufacture knowledge.

Open: exact recipes, resource replenishment, NPC dialogue, full chapter pacing, death, land ownership and final balancing. The approved direction does not approve those detailed mechanics yet.

## Local gathering playtest (December 15)

Implemented a loopback development-only hand-gathering slice behind the existing SPACENOVA_LOOPBACK_ONLY=1 and SPACENOVA_LOCAL_PLAYTEST=1 flags. Seven material definitions use provisional mass/volume and stack limit 100. Fourteen fixed candidate nodes near the arrival site are filtered against the commissioned revision and collision; unobstructed nodes use non-solid temporary procedural meshes with cyan markers. Walk within 2 metres and press G, then I to see the materials. The MapServer surface callback supplies the authenticated pilot pose; a durable inventory grant receipt permits one finite collection per node per pilot. Full inventory does not consume a node. Existing personal storage is preserved; if absent, provision 100 kg / 100 L provisional storage on first collection. Nodes do not regenerate or share depletion in this prototype. No AI3D assets, crafting, pack charge, story advancement or production enablement. Reconnect restores uncollected nodes from receipts. Synthetic collision/database and client-selection tests added; actual EQG node coverage, native playtest, Mix and Node test execution pending.
