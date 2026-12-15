# Groundside infrastructure — first implementation slice

Owner direction, 2026-12-14: begin building the infrastructure after the
Groundside narrative review. The separate chapter, Earth-surface start,
ship-before-courier-licence split and existing-pilot compatibility are the
accepted direction. This does not approve every outstanding balance decision.

## INV-002: item definition foundation

`Core.Inventory.ItemDefinition` and `Core.Inventory.Catalog` establish a
separate personal/industrial item definition layer with exact integer mass
(grams), volume (millilitres), stack limits, and the existing
`Core.Capability.Requirements`. Equippable definitions cannot be stacks.
Malformed definitions, mismatched capability identity and duplicate IDs
fail closed. The existing ship equipment catalog remains unchanged.

No default content is commissioned yet. Suit, cutter, ore, alloy and drive
component identifiers, recipes, capacities and balance must be reconciled with
the Groundside design and technology catalog before enabling actual gameplay.
The tests use explicitly fictional test IDs, not production content.

This is a definition layer, not an inventory persistence or transaction
implementation. No character receives items, knowledge, or a ship from it.

## Dependency order

1. Item instances, stack quantities, capacity and personal slots, with
   authoritative persistence and atomic grants/transfers.
2. Validated facility and deposit anchors in the commissioned surface zone;
   verify walking support, collision and the return route before mandatory use.
3. Active extraction, production recipes/jobs and recovery semantics.
4. Research evidence provenance and lifecycle, with approved content nodes.
5. Groundside chapter transitions, durable receipts and existing-pilot
   compatibility. No first-login gate until all preceding dependencies pass.
6. Probationary courier framing, Supply Line thematic return and passage
   research integration, preserving the existing First Run IDs and rewards.

The starter hull's proposed class is SpaceNova Scout and the proposed
superintendent is Elena Mercer. The research scope and death/recovery,
veteran skip, and calibration trading details require final content decisions.
No production release or account migration is authorized by this slice.

## Verification

Unit tests accompany the definition/catalog layer. Run
`mix test apps/core/test/core/inventory/catalog_test.exs` from the umbrella,
then `mix precommit`. No local Elixir runtime was available during authoring,
so test execution is not claimed.
