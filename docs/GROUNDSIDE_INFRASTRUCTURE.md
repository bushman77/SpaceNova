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

## 2026-12-14 — infrastructure implementation progress

All changes are on main. No login, world-channel or existing ship inventory
path is redirected. All new database migrations are additive.

| Checklist | Implementation | Remaining |
| --- | --- | --- |
| Item definitions | Inventory catalog and capability integration | Commission actual content and values |
| Storage | Normalized storage, stack instances, condition, capacity, slots, same-owner transfers, once-only source grants | Physical access, vehicle/base ownership, request deduplication for transfers, client UI, migration and concurrency tests |
| Surface anchors | Canonical coordinates, commissioned revision, proximity, ground support, connection and power checks | Author and verify actual yard, seam, locker, refinery, bench, fabrication and return-route anchors |
| Extraction | One active pulse requires equipped working tool, available deposit and carry capacity | Runtime scheduling, authoritative deposit state, depletion and grant in one transaction, animation and interaction |
| Production | Recipe requirements, queue/cancel, atomic consumption/output and durable attribution | Approved recipes, machine storage bindings, verified access, actual active work, UI and practice events |
| Research | Persistent ordered analysis, prototype and validation proof, facility and graph checks | World evidence provenance and production-to-trial hooks, actual content nodes, UI and trial recovery policy |
| Groundside | Pure seven-active-step transition engine, step eight complete, explicit mission acceptance, orbital verification, legacy-cohort guard | Row-lock persistence, actual hull/berth settlement, verified event producers, story HUD and onboarding routing |
| SOL narrative | Prior review accepted as direction | Probationary First Run dialogue, Supply Line revision, passage research and safe transit integration |

The seven active Groundside steps are grouped by accomplishment. Completion is
step eight, within the existing 1..10 database constraint. The engine ignores
unverified or wrong-pilot events and accepts orbit confirmation only for the
released hull. The cohort guard defaults to legacy entry; the absence of a
prologue row alone must never move an existing pilot back to Earth.

Production jobs do not reserve inputs at queue time: stock and capacity are
revalidated at settlement, and cancellation leaves inputs untouched. This is
a recoverable transaction model, not a decision about offline manufacturing
or production timing. Research proofs are supplied by trusted owning
components, not by clients; until these components exist, the trial API remains
internal. No content catalog or commissioned site has been invented.

**Activation blocker:** actual AI3D/compiled-zone interaction anchors, collision,
walking support and reliable return access have not been verified. Do not make
Groundside the mandatory login path until these, the server-to-client
integration, the additive migrations, and end-to-end playthrough are verified.
Tests authored but not executed locally. No release or deployment performed.
