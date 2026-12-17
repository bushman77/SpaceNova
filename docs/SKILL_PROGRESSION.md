# Skill progression

Status: **discipline catalog implemented and tested; advancement not
implemented.** No pilot can gain competency yet, because how competency is
earned is still to be balanced. What exists is the structure advancement will
be built on, and the guarantees that keep it from collapsing into a character
level.

## First playable integration (December 16, 2026)

The HUD Progression button opens a Skills tab listing each pilot's stored competency and verified practice count independently. New settled basic polymer, power pack and cutter crafts record one chemistry, energy systems and mechanical engineering event respectively; a completed powered deposit cut records one mining event. Only successful new receipts count, atomically alongside inventory changes. Failed or replayed requests, equipment grants and earlier historical work do not count. The Skills view does not advance competency or grant bonuses. Starter hand crafting remains ungated.

The portable research bench additionally records one mechanical engineering practice event when foundation engineering is first validated, and one construction practice event when basic masonry is first validated. Failed stages and replays do not record practice. Projector surveys are advisory and do not grant construction practice. Competency advancement remains disabled.

## What a skill is here

A skill is competency in one discipline, held by one pilot, earned by doing
that discipline's own work. `Core.Skills.Catalog` names fifteen of them:

```text
mining                    chemistry       aerospace_engineering   biotechnology
construction              electronics     energy_systems          xenoscience
mechanical_engineering    piloting        environmental_science   combat
metallurgy                navigation      medicine
```

Section 18 of the direction lists thirteen. `energy_systems` and `xenoscience`
are added because section 21 names both as foundational research disciplines
and the illustrative technology graph assigns nodes to them; a technology
cannot belong to a discipline the skill catalog does not have. The remaining
list is unchanged.

## What the code guarantees

These are enforced by tests, not by convention:

- **No overall figure exists.** There is no total, no character level, no
  experience pool and no average. A test asserts that no such function is
  exported, so adding one later is a deliberate act that breaks a test rather
  than a quiet convenience someone slips in.
- **Disciplines never convert.** Competency in metallurgy is not competency in
  piloting, and a requirement for one is never satisfied by any amount of
  another, however advanced.
- **Every benefit is bounded.** `bounded_bonus/4` runs from nothing at
  untrained to a caller-stated maximum at the discipline's ceiling, and never
  leaves that range whatever level is claimed. An unrecognized discipline
  yields nothing, never a default.
- **An unrecognized discipline confers nothing.** `clamp_level/3` sends an
  unknown field to untrained rather than to a ceiling, so a typo cannot grant
  mastery.
- **Zero is a real value.** Untrained is a competency of zero, not an absent
  record, so a pilot who has never mined is described rather than undefined.

## What is deliberately absent

`max_level` is a structural ceiling, present so that every derived benefit is
bounded. **It is not an approved balance figure.** Neither are the per-benefit
maxima, which are supplied by whatever rule reads a competency and remain
subject to review one at a time.

There is no advancement curve, no training mechanic, no specialization rule and
no anti-exploitation rule, because section 18 defers all four. The persistence
layer records a per-discipline practice counter and nothing converts it into a
level; see [research system](RESEARCH_SYSTEM.md) for how that is stored.

A practice counter is not general experience. It is scoped to one discipline,
never pooled, never spent, and cannot be moved. That distinction is the whole
point: the forbidden model is one pool of points a player distributes, and this
is the opposite — a separate record of having actually done each kind of work.

## Tests

`apps/core/test/core/skills/catalog_test.exs` — 13 tests covering the discipline
set, the absence of any overall figure, rejection of non-disciplines, level
bounds and clamping, benefit bounds and monotonicity, float arithmetic, and
wholesale catalog replacement for balancing.

Executed locally under Elixir 1.14 against the pure Core modules. The project
targets Elixir 1.18, and `mix test`, `mix format --check-formatted` and
`mix precommit` have not been run; see the changelog entry for exact status.

## Open

- Advancement curve, ceilings and training mechanics (section 37).
- Which benefit each discipline confers, and at what maximum.
- Anti-exploitation rules for repetitive low-value actions.
- Whether specialization caps total breadth, and if so how.
