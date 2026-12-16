# SpaceNova — energy systems

**Direction accepted December 15, 2026.** Design contract; not commissioned gameplay. Numerical balance, research IDs, facilities and exact technology edges remain provisional.

## One discipline, different physical equipment

Energy systems begins in Groundside: a pilot assembles a Basic Power Pack from salvaged components and uses it to power a Basic Cutter. Research builds on that foundation throughout the campaign. The pack does not literally become a starship reactor. Knowledge, proven designs, materials and manufacturing techniques carry forward.

| Equipment family | Purpose | Installation |
| --- | --- | --- |
| Basic Power Pack | First handheld powered tools | Pilot power_pack slot |
| Advanced Power Pack | Higher-demand tools, shields and life support | Pilot power_pack slot |
| Industrial Power Module | Construction, refining and other machinery | Compatible machine or base power interface |
| Vehicle Power Module | Ground vehicles and vehicle systems | Compatible vehicle installation |
| Spacecraft Power Core | Onboard systems, startup and propulsion | Compatible spacecraft power-core interface |
| Advanced Reactor | Higher-demand spacecraft and interstellar systems | Compatible spacecraft installation |

The back slot is independent of the wearable power-pack slot. A personal pack cannot satisfy a ship-core requirement. Do not require wearing a personal pack to operate a correctly powered ship. A personal pack may later provide emergency startup or auxiliary power only if an explicit compatible interface is designed.

## Research dependencies

Illustrative dependencies, not finalized runtime catalog IDs:

```mermaid
flowchart TD
  A[Basic pack assembly practice] --> B[Energy storage]
  A --> C[Power distribution]
  B --> D[Advanced personal pack]
  C --> D
  B --> E[Industrial energy systems]
  C --> E
  F[Precision electronics] --> E
  E --> G[Vehicle power module]
  E --> H[Spacecraft power-core engineering]
  I[Alloy engineering] --> H
  J[Thermal management] --> H
  F --> H
  H --> K[Spacecraft propulsion integration]
  L[Aerospace engineering] --> K
  H --> M[Advanced reactor research]
  N[Exotic material and energy discoveries] --> M
```

Basic pack assembly is an ungated tutorial recipe. Practice and prototype evidence can reveal later research opportunities; crafting an item does not automatically unlock all successor technologies. Each incoming dependency is proposed and subject to review against the existing technology catalog. The energy-systems discipline integrates with electronics, metallurgy, aerospace and new system discoveries. No global level, linear mandatory upgrade ladder or automatic research transfer from equipment ownership.

## Common energy model

- Capacity: stored energy, distinct from instantaneous output.
- Charge: currently available energy, bounded by capacity.
- Output: maximum deliverable power; simultaneous devices must remain within the budget.
- Efficiency: energy drawn per unit of useful work.
- Thermal management: ability to reject heat and avoid overload, subject to later thermal rules.

Use canonical units (proposed joules for energy, watts for output, seconds for elapsed time) and authoritative integer/fixed-point accounting before selecting values. Capacity is not output. A source with sufficient remaining energy may still be unable to operate a device with a higher power demand. Efficiency and heat must not be invented by the client. For early playtests only implement the smallest necessary subset; avoid introducing dummy temperature simulation or meaningless statistics.

## Operating and recovery rules

The personal pack and cutter can be crafted without a powered tool. To extract with a cutter, the pilot must possess the compatible tool, have a usable pack equipped and enough charge/output to perform the verified extraction. No pack, depleted charge, incompatible hardware or insufficient output means no powered extraction or resource grant. Later shields and life support share the available output, with explicit allocation and safety rules reviewed before enabling those systems.

Define a reliable accessible charging/recovery source before the powered extraction tutorial becomes mandatory. A new pilot cannot be soft-locked by a discharged pack, lost equipment, depletion or unaffordable power. Initial charge after fabrication, charge rate, cost, pack swapping and offline charging are not yet decided. Gathering by hand remains possible. No offline mining.

Charge is server-owned, bounded and persistent per physical pack/core, separate from condition. Transfer retains stored charge and does not duplicate energy. Concurrent requests cannot spend the same charge twice. Extraction settlement must validate location, node availability, tool, pack and capacity, then settle energy expenditure and resource yield consistently with a replay-safe transaction. Failed requests must not grant resources or double-consume charge. Power changes and inventory updates are returned as authoritative snapshots.

## Spacecraft gate

The grounded starter airframe needs a compatible serviceable installed power core and a functional propulsion system before release to powered flight. Core output must cover the relevant startup and essential flight demands; stored charge or available generated energy must meet the operation's requirements. Merely owning a personal pack, a core in the backpack or a research flag cannot power a ship.

The ship's approved recovery tutorial must teach energy-system discovery/research, fabrication or recovery of compatible power hardware, fitting, and verification before lift-off. Preserve the existing drive survey, alloy refining, research and component fabrication payoff; do not silently substitute a reactor for the drive or change story identifiers. The exact starter ship fault, core vs drive repair sequence, generation/propulsion model, emergency reserves, brownout and in-flight failure behavior are open design decisions. Existing operational ships and pilots must not lose flight or progress because a future power-core migration has not yet commissioned their hardware.

A pilot may operate a compatible commissioned ship without knowing how to manufacture or repair its power core, consistent with SpaceNova's ownership/use/knowledge separation. Explicit justified operation skills remain possible under the existing capability model, but no arbitrary research gate on use.

## Implementation order and acceptance

1. Groundside material nodes, Basic Power Pack and Basic Cutter recipes, persistent pack instance and wearable slot. Both craftable from hand-gathered materials; reconnect retains ownership and equipped state.
2. Authoritative bounded pack charge, compatible powered cutter extraction, charging/recovery path and inventory/HUD energy indication. Verify no-pack, empty-pack, insufficient-output, wrong-tool, invalid-distance, full-inventory, replay, concurrent-use and reconnect cases. Verify no double expenditure or yield and no permanent tutorial soft lock.
3. Integrate energy research with the existing capability/technology graph. Add advanced packs and powered devices only as actual gameplay needs them.
4. Industrial and vehicle sources, then commissioned ship core installation and validated startup/flight gate. Regression-test existing operational fleets and First Run before any migration or mandatory gate.
5. Expand reactor technologies as new system discoveries and propulsion needs justify them.

AI3D supplies original wearable power-pack, industrial module, vehicle module and spacecraft core assets with appropriate scale and attachment interfaces. SpaceNova owns energy rules, persistent state, item definitions and technology prerequisites. No asset generation, code, migration, release or gameplay change is performed by this document.
