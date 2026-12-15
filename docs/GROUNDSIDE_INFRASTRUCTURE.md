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

## Player-placeable equipment — first server slice (2026-12-15)

The actual territorial-claim/0001 local candidate passed validation on the
owner's machine: 4,364,068 bytes, matching SHA-256 and referenced embedded
base-colour texture. The original AI3D identity is preserved.

Equipment is independent of EQG terrain and has a server-owned world instance.
The first internal placement foundation includes a pure candidate survey,
a placed_equipment persistence migration and IndustrialInventory.place_equipment/7.
The owning world must supply serialized current pilot facts, occupied bounds and
placement permission; clients must never supply them. A server-configured
item-to-revision binding (:spacenova, :placeable_equipment) and valid inventory
equipment definition are prerequisites; neither is populated by default.
The transaction verifies the source files, serializes placement writers, checks
the pilot's personal inventory, computes height and rotated conservative bounds,
rejects overlap, and atomically consumes one item and inserts the instance with
condition, owner, model and manifest digests. Duplicate request keys replay
the original result or reject a changed request. No production item grant,
mass, recipe, claim size or land permission policy has been decided.

Candidate survey is deliberately limited to the commissioned flat Earth
120 m footprint, 4 m placement reach, 0.25 m ground samples, 0.10 m maximum
sampled relief and the existing index's 2 m vertical ceiling. The collision
index does not resolve the lowest 0.22 m floor-contact band; the samples and
conservative rotated AABB are not exact foundation or mesh certification.
These provisional placement limits are for internal validation only.
No live world callback, movement collision, instance broadcast, asset install,
renderer/ghost, pickup, territory reservation or claim rights are enabled.
Do not expose the settlement to gameplay until those prerequisites and the
transaction/migration/replay/concurrency tests have been verified. Pure
geometry tests are added; no local Mix or database execution was possible.

## Authenticated equipment integration

The `pilot_inventory` response now includes existing personal storage. The `equipment_placement_preview` channel accepts an owned entry ID and desired x/z/yaw, with authoritative pose, region and other pilot bounds supplied by MapServer. Survey returns `can_confirm: false`. Server-configured bindings must pin both `model_sha256` and `manifest_sha256`. No items are automatically provisioned. The internal settlement primitive is tested using a synthetic flat surface and equipment fixture. Run `MIX_ENV=test mix test test/spacenova/world/equipment_settlement_test.exs` from apps/spacenova. Public confirmation, placement controls, protected-area policy, persisted collision restoration and native asset delivery are not yet enabled.

## Persistent equipment collision restoration

When compiled Earth is commissioned, startup restores the entire local region's placed equipment bounds from PostgreSQL before starting Core.World.Supervisor. Invalid rows, overlapping bounds, blocked protected corridor, excess capacity or revision mismatch prevent startup rather than silently omit colliders. Existing compiled movement and pose checks consult the immutable snapshot without database queries per movement step. Horizontal AABBs are conservatively solid for all supported walking heights; no exact narrow-phase, stacking or climbing. The provisional protected rectangle is x=-1..1, z=-1..9 metres (arrival and return shuttle) and capacity is 512 objects. These are development safety limits, not claim zoning. The survey and settlement reject this rectangle and excess capacity. The startup restoration requires the placed_equipment migration to have run. No runtime snapshot replacement, client collision replication, durable renderer instances, or live confirmation route yet. New tests are unexecuted in the authoring environment.

## Restored equipment client synchronization

The restored collision snapshot now carries a public immutable instance list for the same EQG revision, including asset/model identity and transform but no account, inventory or request metadata. The authenticated `surface_equipment_snapshot` channel reads that snapshot through the map's live surface-session guard. On entry/reconnect, the native client requests the snapshot after static collision loads and verifies each required locally installed GLB by digest. Unique static models are decoded once and instanced at their durable transforms. The local movement wrapper uses the same conservative horizontal bounds and 0.30 m pilot expansion; placement advisory checks also include the protected corridor. No movement prediction starts until the full snapshot renders successfully. Missing/corrupt assets, revision mismatches, invalid bounds or the provisional 128 MiB unique compressed model budget stop movement and show a reconnect status. No model bytes are sent via Phoenix. No live update stream or placement confirmation is enabled yet. Browser/native integration and new regression tests remain unverified.
