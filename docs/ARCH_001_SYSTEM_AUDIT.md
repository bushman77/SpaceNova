# ARCH-001 — Existing gameplay system audit

Status: **audit complete, no design approved and no runtime change made by this
document.** Every row below was established by reading the code at the HEAD
recorded here, not by running it. Elixir is unavailable in the environment that
produced this audit, so no `mix` compilation, test or migration was executed;
claims about runtime behaviour are therefore claims about what the source
specifies, not observations of a running server.

- SpaceNova HEAD at audit: `e8be3b2`
- AI3D HEAD at audit: `8d8c956`
- Verified here: `node --test js/game/*_test.mjs` — 810 passing, 0 failing.
- Not verified here: `mix precommit`, `mix test`, any migration, any GUI,
  multiplayer or SBS behaviour.

This audit exists to answer one question before any new schema is written: what
is actually implemented, and what is the smallest compatible architecture that
reaches the game direction? It deliberately records gaps as gaps.

## 1. Compatibility matrix

| Area | Existing implementation | Required future capability | Reusable | Extension needed | Migration | Risk |
|---|---|---|---|---|---|---|
| Player identity | `player_accounts` with hardened state constraints; password reset; unique indexes | Unchanged owner of every container, base, vehicle and skill row | Yes, as the ownership root | Foreign keys from new tables | None | Low |
| Inventory | `SpaceNova.Inventory` over **one JSONB column** `player_equipment.items`, one row per `user_id` | INV-001 container abstraction with many owner types, mass, volume, permissions, location | Transaction discipline and `FOR UPDATE` locking pattern only | New container and item-instance tables | **Yes — structural** | **High** |
| Cargo | `add_cargo/remove_cargo` charge tonnage against `account.ship_id` capacity via `Core.Ships.Catalog` | Per-vehicle and per-spacecraft holds that persist independently of the active ship | Catalog-fixed mass rule; server-owned capacity rule | Container-owned capacity | **Yes** | **High** |
| Legacy skill tree | `player_equipment.skill_points` (`detonation1`, `cruelty1`, `luck1`, …) and `items.skill_tree` (`logdisks`, `research_points`, `reset_count`) | SKILL-001 discipline competencies; §4 forbids general XP and reset-style trees | **No** | Documented retirement path | **Yes, with owner decision** | **High** |
| Item definitions | `Core.Equipment.Catalog` + `Core.Equipment.Item` with categories and inventory buckets | INV-002 definitions carrying mass, volume, stackability, slot, recipes | Yes — catalog shape and `fetch/1` contract | Physical and manufacturing fields | None for the catalog | Low |
| Item instances | **None.** Equipment is a per-ID integer count inside the JSON bag | Individually identified equipment with condition, provenance and modifications | No | New instance table | **Yes** | Medium |
| Fleet | `player_ships` (`user_id`, `ship_id`, unique pair) and `player_ship_conditions` | VEH-001 independent entities with location, cargo, access, power | Ownership and condition persistence | Location, containers, permissions | Additive | Medium |
| Loadouts | `player_ship_loadouts` | Installed equipment per hull | Yes | None identified | None | Low |
| Trading | `SpaceNova.Trade.Market`, credits on the account | QUEST-004 rewards, player economy, contract settlement | Yes | Idempotent settlement receipts | Additive | Medium |
| Faction standing | `Core.Factions`, `solar_piracy_ledgers` | Reputation as a reward type | Yes | None identified | None | Low |
| Planetary movement | `Core.World.MapServer`, `Movement`, `PlanetaryCollision`, `SurfaceTransit`, `PassengerCheckpoint`; 3.6 m/s authoritative surface speed | RES-002 extraction proximity, BASE-002 placement | Yes — authoritative position is already server-owned | Proximity validation for deposits and machines | None | Low |
| Surface placement | `Core.World.SurfaceFootprint` validates grid-aligned rectangles for grade, relief and coverage; `SurfaceStructures` is **preview-only and non-authoritative** | BASE-002 authoritative construction validation | **Yes — this is the placement primitive** | Ownership, claim bounds, collision against existing structures | New base/structure tables | Low |
| Quests | `quest_instances` with revision, status, scope, evidence in `data`, and three DB check constraints | QUEST-002 categories, QUEST-003 alternative solutions | Yes — extend, do not rewrite | Category field, objective kinds | Additive, plus the row below | Low |
| Repeatable contracts | `unique_index(:quest_instances, [:user_id, :mission_id])` | QUEST-004 independent accepted instances and settlement identities | No — the index forbids it | Instance identity separate from mission ID | **Yes — blocking** | Medium |
| Achievements | **None** | ACH-001 evidence-backed accomplishments | No | New table with stable receipts | **Yes** | Low |
| Resources, bases, machines, power, research | **None.** No `Skill`, `Technology`, `Research`, `Mining`, `Base` or `Container` module exists in `apps/` | PART III and PART IV in full | No | Greenfield | **Yes** | Medium |
| Multiplayer | Phoenix channels under `apps/spacenova_web/lib/spacenova_web/channels` | Container, construction and production notifications | Yes | Controlled PubSub topics | None | Low |
| Spacecraft visuals | `ship_model_assets.mjs`: frozen allowlist, procedural fallback, bow-axis fitting | Validated asset integration end to end | Yes | **Receipt verification — see §3** | None | Low |

## 2. Findings that change the plan

**The inventory is not a container system.** It is one JSON document per player,
and the brief's container model is not an extension of it. The reusable part is
the discipline around it, not its shape: every mutation already takes a
`FOR UPDATE` row lock inside a transaction, mass comes from the catalog and never
from the client, and capacity is computed server-side. Those rules should carry
forward verbatim into INV-001. The storage should not.

**Cargo is not attached to a ship.** `add_cargo/3` locks the account, reads the
manifest from the player's own equipment row, and checks it against the capacity
of whichever hull `account.ship_id` currently names. Selling or switching ships
therefore reinterprets the same stored tonnage against a different limit. Any
per-vehicle hold is a behavioural change, not just a schema change, and needs an
explicit migration decision about where existing tonnage lands.

**The legacy skill tree contradicts §4 and cannot be silently dropped.**
`skill_points` and `items.skill_tree` encode exactly the general-progression
model the game direction forbids, including a reset counter. They are live
columns on a table with player data. §37 does not list their retirement, so this
audit raises it: the owner must choose between preserving them as inert history,
migrating any earned value into discipline competencies, or clearing them. This
document does not choose.

**Repeatable contracts are blocked at the database, not in application code.**
The unique index on `(user_id, mission_id)` permits exactly one instance of a
mission per pilot. QUEST-004 requires independent accepted instances with their
own settlement identities. That is a migration, and it must preserve existing
instances and their receipts.

**The planetary foundation is better than the brief assumes.**
`SurfaceFootprint` already rejects unaligned, oversized, uncovered and
excessively graded footprints, and `SurfaceStructures` is explicit that it is a
preview with no placement authority. BASE-002 can build authoritative validation
on top of an existing, tested primitive instead of introducing a competing world
representation, which §11 forbids.

## 3. Milestone 0 is not complete

The brief directs that spacecraft construction, optimization and validated asset
integration remain the immediate priority, and that dependent gameplay work must
not begin on an unfinished foundation. It is unfinished.

AI3D `8d8c956` closed OPT-006C on the producing side: `ai3d install-ship`
enforces the runtime manifest when present, refuses a preview whose SHA-256 does
not match the manifest, blocks on confirmed interference and on an unsatisfied
strict budget, and records each installed asset's identity in
`.ai3d-install.json` beside the GLB. That commit records its own remaining gap,
and `docs/RUNTIME_MANIFEST.md` repeats it: the game does not read the receipt to
verify what it holds before loading.

Reading `ship_model_assets.mjs` at `e8be3b2` confirms it. `installShipVisual`
resolves a path from the frozen allowlist and calls `loadGltf(path)`, which is a
plain `GLTFLoader.loadAsync(url)`. No digest is computed and the receipt is never
fetched. The validated-asset chain is therefore Studio → manifest → install →
**unverified fetch** → renderer.

Two further points follow from the code rather than from the brief. First, the
repository already has the verification convention this needs:
`compiled_surface_art.mjs` fetches archive bytes, computes a SHA-256 through
`crypto.subtle.digest`, and refuses the archive on mismatch. Second, the
existing `parseGltf: bytes => new GLTFLoader().parseAsync(bytes, "")` seam used
for the hangar character and the compiled surface is what allows bytes to be
verified before they are parsed; verifying a GLB that then resolves external
`.bin` or texture files over the network would leave the hole open, so a
single-file GLB remains a requirement of the contract, not an incidental
property of the current exports.

This is the smallest independently testable milestone available, it is blocked by
none of the open decisions in §37, and it is verifiable in an environment without
Elixir, PostgreSQL or a GPU. It is implemented next.

## 4. Smallest compatible architecture

Sequencing follows the brief's dependency order, adjusted only where this audit
found evidence to justify it:

1. **Close OPT-006C consuming-side verification.** Client-only, no schema.
2. **Record the inventory migration design** before writing it, including where
   existing cargo tonnage and the legacy skill tree land. Both need owner input.
3. **Container and item-instance tables** alongside the JSON bag, not replacing
   it, so existing cargo and equipment keep working while the new path is proven.
4. **Resource deposits on top of `SurfaceFootprint`**, reusing its grade and
   coverage rules rather than adding spatial validation.
5. Skills, technology catalog, bases, machines — in the brief's order.

The quest, faction, trade, movement and channel systems are extended in place
throughout. None of them is rewritten.

## 5. Open decisions this audit adds to §37

- Retirement path for `player_equipment.skill_points` and `items.skill_tree`.
- Where existing cargo tonnage lands when holds become per-vehicle.
- Whether `quest_instances` gains an instance identity or repeatable contracts
  move to their own table.
- Whether an installed spacecraft asset with no receipt should render. This
  audit's implementation refuses it; see `docs/SPACECRAFT_ASSET_VERIFICATION.md`.
