# Capability model

Status: **implemented and tested as pure logic; not wired to gameplay.** No
inventory, loadout, repair or manufacturing path calls it yet. Nothing a player
does today is decided by it.

This is section 5 of the game direction expressed as code, and it is the piece
that makes the rest of advancement load-bearing. Personal competency and a
technology graph are records nobody consults until something asks "so what may
this pilot actually do?"

## The seven capabilities

| Capability | What it actually takes |
|---|---|
| `:own` | A valid acquisition. Nothing else. |
| `:equip` | A slot it fits, and owning one. |
| `:operate` | Genuine operating competency, where any is justified. |
| `:benefit` | Having a working one equipped. |
| `:repair` | Researched knowledge, competency, tools and materials. |
| `:manufacture` | Researched technology, competency, a facility and materials. |
| `:trade` | Owning it, and permission to transfer it. |

Each is resolved independently. `Capability.assess_all/3` returns the whole
table for one thing and one pilot, which is what an inspection panel wants:
wearable yes, repairable not yet, and the reason.

## The consequence that matters

Player A researches sealed environment systems, trains environmental science
and chemistry, builds a laboratory, and manufactures a suit. A gives it to
Player B, who has none of that.

B can own it, wear it, operate it, is protected by it, and may trade it on. B
cannot repair it and cannot build another, and the refusal names exactly what is
missing: the technology, the competency, the laboratory, the materials. When B
later researches the technology and trains environmental science to 2, repair
starts working — and manufacture still does not, because repair competency is
not manufacturing competency.

Ownership transfers. Understanding does not. That is the whole rule, and it is
the first test in `capability_test.exs`.

## What the model refuses to express

**There is no way to require research in order to own or to benefit from
something.** Section 5 forbids gating basic ownership and use that way, and
`Requirements` simply has no field capable of saying it — a test asserts the
absence of `required_technologies`, `owning_technologies` and `required_level`.
A future design that wants that behaviour has to change the data model
deliberately rather than pass a flag.

**There is no character level anywhere.** Every refusal names a specific missing
technology, competency, facility, tool or material. That is also what makes a
refusal explainable rather than merely final.

**Manufacturing does not require owning one.** Deliberately: being able to build
a thing is what the research was for, and requiring an example to copy would
make the first of anything impossible.

## Operating competency

`operating_skills` exists because section 5 permits operation-specific training
"where genuinely justified" for complex machinery. It is empty by default and
should stay empty for anything a person could reasonably work out.

The failure mode is real: populate it across the board and it has become the
disguised character level the same section forbids. The struct therefore
carries `operating_note` so the justification is recorded next to the
requirement, and a reviewer can see whether one was ever offered.

## Things pilots cannot make or mend

`manufacture: nil` and `repair: nil` are meaningful, not missing data. A
derelict's alien reactor may be ownable, repairable and even flyable without
anyone in human space knowing how to build one. `:manufacture` on it is refused
as `{:not_manufacturable, id}` rather than as a long list of absent
prerequisites, which is a different and more honest answer.

## Condition

`:benefit` requires an equipped instance above a serviceability threshold, which
defaults to "better than destroyed" and is a caller's option rather than a
constant. Whether partial condition should degrade a benefit smoothly is a
balance question this does not answer; it only guarantees that a wrecked suit
protects nobody.

Repair additionally requires an owned instance that is actually damaged, so a
pilot cannot grind repairs on intact equipment.

## Failing closed

An unrecognized discipline in a recipe is never satisfied, however high the
pilot's level in it. A typo in a recipe therefore blocks the action instead of
quietly removing the requirement. An unknown capability is refused rather than
permitted. A holder built from nothing can do nothing but be described.

## Tests

`apps/core/test/core/capability_test.exs` — 29 tests: the full section 5 worked
example across four stages, ownership and use never gated on knowledge, the
structural absence of a research-on-ownership field, manufacture without owning
one, every requirement named individually when absent, unmakeable and
unmendable things, slot occupancy and re-equipping, owning versus wearing,
wrecked equipment, the caller-chosen serviceability threshold, justified
operating competency, trade permission, failing closed, and instance-level
ownership.

Executed locally under Elixir 1.14: **93 tests, 0 failures** across all four
Core suites together. The project targets Elixir 1.18; CI compiles `lib/` with
warnings as errors. `mix test`, `mix format --check-formatted` and
`mix precommit` were not run, because hex.pm is unreachable from the authoring
environment.

## Next

The model is inert until something calls it. In dependency order:

1. **Item definitions carrying these requirements** (INV-002). `Core.Equipment.Item`
   has no mass, volume, slot or recipe fields yet, and
   `Core.Equipment.Catalog.inventory_bucket/1` raises on any category beyond
   laser, generator and shield — which blocks adding a suit at all.
2. **Recipes** (INDUSTRY-001), at which point `Step` becomes the requirement half
   of a real production chain and technology unlock ids can be validated against
   the recipe catalog.
3. **Facilities as real machines** (BASE-003), after which a facility requirement
   can be satisfied rather than only stated.
