# SpaceNova — quest and achievement dependency graph

Status: design direction approved for documentation, 2026-12-14. No new playable missions, achievements, schema changes or release commitments. Spacecraft construction remains the immediate implementation priority.

Related: [Game direction](GAME_DIRECTION.md), [Technology graph](TECHNOLOGY_GRAPH.md), [story bible](story/README.md), [campaign](story/CAMPAIGN.md) (author-only spoilers), [mission contract](story/MISSION_DESIGN.md), [SOL chapter register](story/01-sol/README.md).

## 1. Preserve the existing story

The Fractured Passage is the existing proposed five-act, 29-system campaign. It starts with the implemented First Run prologue and develops through the SOL chapters. Preserve the authored plot, revelation order, permanent NPC identities, accepted missions, progress, evidence and reward receipts. The chapter register records Leaked Routes as partially playtested, Following the Money as partially implemented, Supply Line as a draft, and Beyond the Frontier and The Gateway as planned. Do not replace these with a new five-chapter tutorial.

The complimentary SunRacer remains planned. The starting location, introduction of the ship and any new planetary onboarding are undecided. A future surface introduction might precede or lead into First Run, but only through a separately approved, compatible design; do not silently rewrite existing prologue steps or restart existing characters.

The campaign is optional as a play style: a player can choose industry, science, trade or exploration instead of accepting the next mission. Existing travel clearance, physical navigation and story-dependent access rules still apply. Whether alternative non-campaign routes can unlock interstellar travel is an explicit open decision, not an existing entitlement.

## 2. Quest families and responsibilities

| Family | Purpose | Example (illustrative, not authored content) |
| --- | --- | --- |
| Main campaign | Coherent narrative across systems | Investigate a compromised freight route |
| Side quest | Individual stories and local consequences | Restore a settlement refinery |
| Research expedition | Discover scientific evidence and research opportunities | Characterize an unfamiliar mineral |
| Contract | Repeatable or finite economic work with explicit terms | Supply refined metals to a settlement |
| Dynamic encounter | Respond to a world event or scoped interaction | Aid a stranded spacecraft |

An encounter is not automatically a quest. Offers, acceptance, objectives, settlement and recovery retain the existing mission contract. Fixed NPCs remain available in their established roles; story-specific changes must not remove baseline services for unrelated players. Cooperative credit, contract recurrence, public encounter participation and failure semantics require separate approval.

## 3. Dependency graph

Arrows represent information or verified prerequisites flowing between systems; not every quest must produce every output.

```mermaid
flowchart TD
  C["Main campaign"] --> Q["Mission eligibility and acceptance"]
  S["Side quests"] --> Q
  R["Research expeditions"] --> Q
  K["Contracts"] --> Q
  E["Dynamic encounters"] --> W["Authoritative world actions"]
  Q --> O["Active objectives"]
  O --> W
  W --> V["Verified gameplay facts and evidence"]
  V --> M["Quest objective and outcome evaluation"]
  O --> M
  M --> T["Transactional completion and reward receipt"]
  T --> P["Credits, items, reputation, access or evidence"]
  P --> H["Technology discovery / research eligibility"]
  V --> A["Achievement evaluation"]
  T --> A
  A --> J["Persistent personal history"]
```

Technology evaluation remains a separate authority: a quest may reveal a schematic, award a sample or grant verified research evidence. It must not bypass skill, technology, facility or material requirements for technical repair or manufacturing. Equipment recipients gain equipment benefits, not the research behind the item.

## 4. Branches and alternative solutions

Illustrative side quest: a settlement refinery needs a replacement component.

```mermaid
flowchart TD
  N["NPC offers repair assignment"] --> X["Accept and verify requirements"]
  X --> B{"Acquire compatible replacement"}
  B --> F["Fabricate with researched knowledge and facilities"]
  B --> T["Purchase or trade for a replacement"]
  B --> S["Hire qualified technician"]
  F --> V["Verify installation and successful service"]
  T --> V
  S --> V
  V --> H["Complete assignment and issue reward once"]
  V --> A["Evaluate applicable achievements"]
```

Each alternative needs explicit authored eligibility, authoritative proof and consistent reward rules. Buying a component does not grant manufacturing knowledge or a personal fabrication achievement. A qualified technician performs the technical work; paying for repairs does not confer technical competence. Permanent world consequences, shared settlement state and personal narrative state need separate scope and concurrency rules.

## 5. Rewards without general XP

Use actual benefits: credits, equipment, schematics, authenticated research evidence, samples, information, reputation, facility access and approved property or contract rights. A schematic may reveal an opportunity without unlocking its technology. No universal experience points, character-level gates or arbitrary health/combat multipliers. Discipline-specific skills may develop through their own validated relevant actions, not through a generic quest payout.

Rewards require stable IDs, transactional settlement and unique receipts. A repeatable contract has a distinct accepted instance and settlement identity, not a reusable one-time payout. Do not retroactively grant or remove rewards merely because content changes.

## 6. Achievements

Achievements record accomplishments, independently of quest acceptance. Illustrative examples:

| Category | Achievement | Required evidence |
| --- | --- | --- |
| Exploration | First Steps Beyond Sol | Verified arrival outside Sol, not a selected destination |
| Construction | First planetary base | Authoritative completion of qualifying owned structure or base |
| Industry | Commission a refinery | Valid operational commissioning |
| Science | Characterize an unknown mineral | Valid completed analysis |
| Engineering | Manufacture an advanced environmental suit | Actual manufacturing attribution, not possession |
| Aerospace | Construct a spacecraft | Verified successful assembly |
| Commerce | First interstellar trade contract | Settled eligible contract |
| Rescue | Recover a stranded crew | Authoritative rescue outcome |
| Diplomacy | Establish trusted relations | Verified qualifying standing or relationship |

Achievement definitions need stable IDs, scope, exact predicates, attribution and repeatability rules. One-time achievements require a unique receipt per eligible character or account, according to the eventual scope policy. Keep an earned record and timestamp; titles, cosmetics or display options may be considered separately. No mandatory achievement gating or stat bonuses. Hidden achievements must not disclose undiscovered content or spoilers.

## 7. Implementation boundaries (future)

Before changing runtime, audit the actual quest dependency implementation and current inventory, equipment, navigation, faction and story integration. The mission contract already defines server-authoritative objectives, stable identities, validated NPC contact, recovery, transactional progress and unique rewards. The chapter register and roadmap document later mission dependency work; do not assume a particular module path, event bus or schema from the older mission contract.

Prefer existing verified server calls and transactional patterns where sufficient. Proposed events such as resource extraction, material refinement, structure construction, equipment manufacture, research completion and contract settlement are conceptual names only. Each new event requires an actual producer, stable evidence identity, actor and ownership scope, authoritative outcome, and replay policy. Never accept a client-provided completion, reward amount, location or achievement claim. Filter irrelevant high-frequency events; use durable intent/reconciliation if a cross-boundary effect cannot be committed atomically.

Catalog validation should reject missing references, cycles in hard prerequisites, invalid reward or evidence references and impossible mutually exclusive requirements. Branches must specify all-of/any-of semantics. Recurring contracts are runtime instances, not cycles in the static prerequisite graph. Achievements observe committed facts; they should not form a circular dependency with the activity that earns them. Preserve old accepted obligations, mission versions and receipts; specify retry, abandonment, death, lost cargo, disconnect, duplicate events and migration behavior. No offline mining.

## 8. Implementation sequence and open decisions

After spacecraft construction, audit existing systems and review the first playable vertical slice before expanding the quest engine. Keep campaign authoring and approval/playtest gates intact. Proposed later slices: unified inventory and construction/industrial objectives, research expeditions, optional local quests, contracts, achievements and cooperative/dynamic content. Exact sequence depends on available authoritative actions. No milestone implementation is authorized by this document alone.

Open: planetary onboarding and SunRacer timing, alternative passage clearance, quest journal and tracking limits, cooperative credit, shared consequences, contract availability, research rewards, achievement scope and visibility, and offline crafting/research policy. No new lore, rewards, quest availability or dates are finalized.
