# Research system

Status (December 16, 2026): the graph, player persistence, staged trial checks and regional catalog of 25 technology definitions are implemented. The in-game Progression panel now displays the server-filtered graph and each pilot's discipline records. The first portable Basic Research Bench experiments are playable in the commissioned Earth settlement. A valid owned kit and server-verified location enable staged, material-backed foundation engineering and basic masonry; all other research interactions and industrial facilities remain uncommissioned. No technology or competency is gained merely by viewing this panel or performing starter crafting.

The original graph engine tests use illustrative definitions, not campaign content. The default runtime catalog is now `Core.Technology.RegionalCatalog`; deployments can override it with `config :core, :technology_catalog, definitions`. See [regional progression](story/REGIONAL_PROGRESSION.md) and [technology graph](TECHNOLOGY_GRAPH.md).

## Starter experiments

The portable kit is crafted from salvage, includes its introductory workshop reference and a salvaged cell, and is used at the grounded pilot's current position inside the settlement. It has no persistent placed instance. Foundation engineering requires reading the reference, analyzing 1 scrap metal, assembling a test joint with 1 more scrap metal and 1 branch, and validating the joint. Once known, basic masonry consumes 1 granite as discovery evidence, analyzes it, builds a prototype with 2 granite and validates it. Each step explicitly names its expected stage; the server selects an owned kit, validates its site and exact material inputs, generates the proof, and persists the result and resource settlement in the same transaction. A repeated or out-of-order command cannot issue another grant or consume material. Tests for this persistence path are added but await Mix/DB verification.

## The graph

Prerequisites are an expression, not a flat list, so that different genuine
routes to the same knowledge can be described:

```elixir
"exotic_alloy_processing"
{:all_of, ["precision_electronics", "advanced_energy_storage"]}
{:any_of, ["salvaged_schematic", "prototype_validated"]}
{:all_of, ["metallurgy_fundamentals", {:any_of, ["kiln_access", "orbital_furnace"]}]}
```

`{:all_of, []}` is a root with nothing to wait for. `{:any_of, []}` can never
be satisfied, and the catalog rejects it rather than shipping a node no pilot
could ever reach.

Depth is a consequence of prerequisites. Nothing in a definition records a
tier, a rank or a position on a ladder, because a new solar system is supposed
to introduce genuinely different capabilities rather than a stronger version of
the last system's equipment.

## What validation refuses to load

`validate/2` is the gate. It rejects duplicate identifiers, prerequisites
naming technologies that do not exist, the same technology listed twice in one
prerequisite group, self-dependencies, dependency cycles, unknown facilities,
unknown disciplines, skill requirements above a discipline's ceiling or below
zero, prerequisite groups that can never be satisfied, malformed expressions,
blank identifiers, malformed or repeated unlocks, malformed evidence, and nodes
no sequence of research could reach.

Two details matter more than the list:

**Cycles report identically whatever order the catalog was written in.** A
cycle is normalized to start at its smallest identifier, so the same content
error produces the same message in a diff rather than a different one.

**Reachability is only computed once references are sound.** A missing
prerequisite or a cycle already strands large parts of a graph, and reporting
both would bury the cause under its consequences.

Unlock identifiers are *not* checked against real recipes, because recipes do
not exist. Pass the known set as `recipes:` and a typo in an unlock becomes a
validation failure instead of a silent no-op. No change to this module is
needed when the recipe catalog lands.

## Visibility

Six states, kept distinct because collapsing any two loses something:

| State | Meaning |
|---|---|
| `:undiscovered` | No reason to believe it exists. **Never sent to a client.** |
| `:opportunity` | Known to exist, prerequisites unmet. The goal to work toward. |
| `:eligible` | Prerequisites, evidence, facility and skills all satisfied. |
| `:in_progress` | Under research now. |
| `:researched` | The knowledge is held, and stays held if the catalog retires it. |
| `:manufacturable` | Researched, and the industrial system reports it is buildable. |

A technology can be researched while its manufacturing requirements remain
unavailable, which is why the last two are separate. Knowing how a reactor works
is not having a laboratory, a supply chain and the materials.

`:manufacturable` is currently unreachable in practice, by design: the
`manufacturing` set is populated by a production system that does not exist, so
it is empty and researching something never implies the ability to build it.

### Spoiler containment

`Visibility.visible/3` is the only function a transport layer should use to
decide what to send. It drops every `:undiscovered` node server-side. Filtering
in the client would publish the entire graph, including unexplored systems'
research branches and any campaign content gated behind them, to anyone willing
to open a console.

A hidden technology becomes visible when the pilot holds **any one** piece of
its evidence; satisfying all of it is the separate question `eligible?/3`
answers. That is what lets a single recovered sample reveal that a line of
research exists without handing over the whole branch.

### Explaining a lock

`blockers/3` returns every unmet requirement — which prerequisite, which
evidence, which facility, which skill and the level actually held — so the
interface can say what is missing instead of showing a locked node with no
explanation. It is only meaningful for a discovered technology and must not be
rendered for an `:undiscovered` one.

## Retirement, not deletion

Section 19 forbids a catalog change silently revoking knowledge a pilot already
holds. A technology removed from the design is marked `retired: true` rather
than deleted, so stored knowledge always resolves against a real entry.

A retired technology a pilot researched still reads `:researched`. One they
never researched reads `:undiscovered` and cannot be worked toward: a tombstone
exists so records resolve, not so it becomes a goal.

**Open:** research already *in progress* when its technology is retired
currently reads `:undiscovered`, so it disappears from the pilot's view and
leaves a row nothing will complete. In-progress research is not acquired
knowledge, so section 19 does not settle this. The choices are to surface it as
abandoned, to complete it as a courtesy, or to cancel it explicitly. It is not
decided here and no code depends on the current behaviour.

## Original implementation limitations (historical)

The original engine limitations below predate the staged research persistence and regional catalog. Facilities and the player-facing research interaction remain uncommissioned.

- **The research lifecycle.** Section 22's discover → sample → analyze →
  prototype → validate → acquire sequence is modelled only as the `:in_progress`
  state. Duration, interaction, collaboration and the offline policy are all
  open decisions in section 37, and building a progression engine before they
  are settled would prejudge them.
- **Facilities as real machines.** `Core.Technology.Facility` names eight kinds
  so the catalog can be validated against a closed set and a typo fails at load
  rather than at runtime. No facility can be built, placed or powered yet, so a
  technology requiring one can never currently be eligible. That is honest
  rather than broken: the requirement is real and the machine is missing.
## Persistence

Three tables, not columns on `player_equipment`: competency and knowledge are
not items, and that row is a single JSON document the ARCH-001 audit records as
needing replacement rather than extension.

| Table | Holds |
|---|---|
| `player_skills` | One row per pilot per discipline: `level` and `practice_events` |
| `player_technologies` | One row per pilot per technology: `in_progress` or `researched` |
| `player_discoveries` | One row per pilot per piece of evidence |

Each has a unique index on its pilot-and-subject pair, so a duplicate event, a
reconnect or a repeated dialogue cannot grant the same thing twice: the second
attempt is a no-op rather than a second row. `player_technologies` carries a
check constraint admitting only two states — in progress with no completion
time, or researched with one that cannot precede the start.

`SpaceNova.Research` has **no function that deletes acquired knowledge**, which
is how section 19's rule is kept rather than merely stated. `complete_research/2`
only ever advances a row that is already in progress, so a stray completion
event cannot award a technology the pilot never began, and completing twice
succeeds without changing anything.

Stored discipline names are resolved against the catalog rather than through
`String.to_atom`, so database content cannot create atoms and a discipline
removed from the catalog cannot be revived by reading an old row.

`knowledge/1` returns `facilities` and `manufacturing` empty, because no
facility can be built and no production system exists. They are present so
callers already pass a complete model and so a technology requiring a laboratory
correctly reports as not eligible rather than quietly skipping the requirement.

The `practice_events` counter records that a pilot did a discipline's work.
Nothing consumes it. It is not experience: it is per discipline, never pooled,
never spent and never transferable.

**Historical verification status.** hex.pm is unreachable from the authoring
environment, so the umbrella's dependencies could not be fetched and this layer
was never compiled against Ecto locally, never had its migration run, and has no
tests. CI on commit `c47ea63` compiled it with `mix compile --warnings-as-errors`
against the project's own Elixir and Ecto, which confirms the schemas, queries
and contexts are valid and warning-free. Compiling is not working: running the
migration and exercising these functions against a real database is required
before relying on them. The December 16 progression integration adds projection tests and receipt practice assertions; server tests and live playtest of that integration are pending.

## Tests

- `apps/core/test/core/technology/catalog_test.exs` — 31 tests: the empty
  shipped catalog, a sound cross-system graph, expression flattening,
  satisfaction including nested routes and fail-closed malformed expressions,
  every rejection above, order-independent cycle reporting, cascade
  suppression, deterministic problem ordering, and lookup.
- `apps/core/test/core/technology/visibility_test.exs` — 20 tests: knowledge
  assembly defaulting to empty rather than absent, discovery by partial
  evidence, each state transition, research not conferring manufacture,
  per-discipline skill gating, retirement, spoiler containment, and blockers.
- `apps/spacenova/test/spacenova/research_test.exs` and `skills_test.exs` — 39
  database-backed tests covering idempotent grants, prerequisite and competency
  gating, probe resistance, cross-pilot isolation, level clamping, practice not
  conferring level, and the absence of any revocation path. **Written but never
  executed**: hex.pm is unreachable from the authoring environment, so these run
  for the first time on a machine that has the dependencies and a database.

Executed locally under Elixir 1.14 against the pure Core modules. The project
targets Elixir 1.18, and `mix test`, `mix format --check-formatted` and
`mix precommit` have not been run.
