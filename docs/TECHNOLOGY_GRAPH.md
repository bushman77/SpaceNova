# SpaceNova — interstellar technology dependency graph

Status: regional direction approved December 16, 2026. The default runtime catalogue now contains 25 research definitions across SOL and the first five expansion systems, with staged trial location checks. Foundation engineering and basic masonry now have portable bench experiments; other facilities, evidence-producing gameplay, industrial recipes and passage authorization remain uncommissioned. See [regional progression](story/REGIONAL_PROGRESSION.md).

## In-game view (December 16, 2026)

The HUD Progression button opens the Technology tab, a read-only projection of the server's visible graph. Connected nodes show their real dependencies and requirements, with hidden prerequisite identities replaced by a generic undiscovered label. Selecting a node explains missing evidence, facility, skills and research location. The graph itself does not grant knowledge or authorize manufacture or travel. The Foundation engineering and Basic masonry inspectors now offer material-backed staged actions at the portable Basic Research Bench. Basic masonry has three projector blueprint unlocks; these are survey designs, not yet commissioned construction recipes. The companion Skills tab displays independent competency and verified practice.

## Design contract

- Progression has no universal character level or general XP gate. Personal skills and researched technological knowledge are independent.
- The technology model is an extensible directed acyclic graph (DAG), not a fixed tier ladder. A node can have several prerequisites from different disciplines and systems; one prerequisite can feed many later technologies.
- Exploration reveals new research opportunities in each solar system. The graph may contain undiscovered nodes; a player's visible graph is a projection of their discoveries, not the complete authoring catalog.
- Discovering a resource does not automatically unlock a recipe. Samples, analysis, appropriate facilities, prior knowledge and prototype testing may be required.
- Equipment ownership and use do not confer research. Technical repair and manufacture require relevant unlocked knowledge, skills, facilities and materials. A recipient can use a traded suit without knowing how to repair or reproduce it.
- Active mining only: no extraction or resource accrual based on disconnected time. Whether already-started research, refining or fabrication progresses offline remains undecided.
- Technologies should offer distinct capabilities and useful alternatives rather than force every system into a linear sequence of increasingly powerful gear.

## Illustrative dependency graph

Arrows point from prerequisite to dependent technology. Every incoming prerequisite arrow in this example is required. System A/B/C are placeholders for future authored content, not names or resource promises.

```mermaid
flowchart TD
  subgraph SOL["Sol — foundational knowledge"]
    M["Basic metallurgy"] --> A["Alloy engineering"]
    E["Electronics"] --> P["Precision electronics"]
    C["Chemistry"] --> B["Biochemical analysis"]
    N["Energy systems"] --> G["Power distribution"]
    ME["Mechanical engineering"] --> F["Industrial fabrication"]
    A --> F
    P --> F
    F --> AE["Aerospace engineering"]
    ENV["Environmental science"] --> LS["Life-support engineering"]
  end
  subgraph SA["Future system A — material discovery"]
    SA1["Unfamiliar mineral sample"] --> SA2["Material characterization"]
    SA2 --> SA3["Exotic alloy processing"]
  end
  subgraph SB["Future system B — energy discovery"]
    SB1["Unfamiliar energy-bearing sample"] --> SB2["Energy characterization"]
    SB2 --> SB3["Advanced energy storage"]
  end
  subgraph SC["Future system C — biological discovery"]
    SC1["Organism sample"] --> SC2["Biological characterization"]
    SC2 --> SC3["Applied biotechnology"]
  end
  A --> SA3
  N --> SB2
  B --> SC2
  SA3 --> R["Experimental reactor research"]
  SB3 --> R
  P --> R
  R --> DP["Advanced propulsion"]
  AE --> DP
  R --> IP["Industrial power systems"]
  G --> IP
  SC3 --> AD["Environmental adaptation"]
  LS --> AD
```

Discovery and sample nodes are evidence gates, not research unlocks awarded simply by visiting a system. The diagram abstracts the distinction; the eventual catalog must distinguish evidence requirements from technology prerequisite edges.

Foundational disciplines include metallurgy, chemistry, electronics, mechanical engineering, aerospace engineering, energy systems, environmental science, biotechnology and xenoscience. No assumption is made that every player begins knowing them or that all disciplines are visible initially.

## Energy-systems progression

The December 15 direction makes personal power the foundation of powered tools, vehicles, industry and spacecraft. Basic Power Pack assembly is taught in Groundside with no research prerequisite. Subsequent knowledge in energy storage, distribution, conversion and heat management enables increasingly capable modules. The wearable pack is a distinct physical device from industrial modules and ship cores; a compatible installed spacecraft power core is mandatory for powered flight, not a character-level requirement or proof that the current pilot researched it.

See [Energy systems](ENERGY_SYSTEMS.md) for the proposed dependency branch, operating rules and implementation gates. It extends the graph above rather than replacing its independent metallurgy, electronics and aerospace dependencies.

## Discovery and research lifecycle

```mermaid
flowchart LR
  D["Discover"] --> S["Collect samples"]
  S --> A["Analyze in laboratory"]
  A --> H["Investigate applications"]
  H --> P["Fabricate and test prototype"]
  P --> U["Research unlocked"]
  U --> M["Manufacture or repair with required facilities"]
```

Not every technology must require all stages. A technology definition specifies applicable evidence, research and facility requirements. The exact activity and timing mechanics are open design decisions.

## Proposed domain model (not implementation)

| Concept | Responsibility |
| --- | --- |
| Technology definition | Stable ID, discipline, provenance or discovery scope, prerequisite IDs, evidence requirements, required skills/facility, unlocks |
| Discovery evidence | Observed phenomena, analyzed samples, authenticated research or prototype results |
| Player knowledge | Discovered and researched technology IDs, recorded evidence |
| Personal skill | Independent discipline-specific competency |
| Research facility | Physical machine, capabilities, power, input/output storage and permissions |
| Recipe or repair operation | Required research, skills, equipment, materials and operation-specific conditions |

Suggested definition shape (illustrative Elixir map, not a new runtime struct):

```elixir
%{
  id: "experimental_reactor",
  discipline: :energy_systems,
  prerequisites: ["exotic_alloy_processing", "advanced_energy_storage", "precision_electronics"],
  evidence: ["reactor_prototype_validated"],
  facility: :physics_laboratory,
  unlocks: ["experimental_reactor_recipe", "experimental_reactor_repair"]
}
```

When implementation begins, audit the existing quest dependency engine and inventory, fleet and equipment contracts. Reuse proven validation patterns rather than assuming the quest schema is appropriate for research.

Validate unique stable IDs, missing references, duplicate edges, self-dependencies, cycles and unreachable prerequisites before accepting a catalog. Validate referenced facilities, recipes and skills separately. Server-authoritative unlock operations must check prerequisites and evidence, avoid duplicate grants, and persist knowledge transactionally. Preserve unknown/hidden nodes in the server catalog without exposing undiscovered details to clients. Adding content must not silently revoke previously acquired knowledge; migration and versioning policy require explicit design.

## Industrial and inventory implications

Use common inventory/container semantics where appropriate for personal storage, vehicle cargo, base storage and machine inputs/outputs. Physical transfers need location, access and capacity checks. Construct bases and install manufactured research/processing equipment; knowledge alone is insufficient to operate a production chain. These are design requirements for later work, not a schema change.

## Open decisions

Initial spawn and SunRacer introduction, actual system-specific discoveries, precise skill development, research duration and offline policy, collaboration and knowledge sharing, prototype mechanics, catalog versioning, and technology balance remain unresolved. Do not treat the example graph as a finalized content catalog.
