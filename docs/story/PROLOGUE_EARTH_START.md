# SpaceNova — Prologue revision: researching your way off Earth

> **December 15, 2026 — approved opening direction:** The pilot starts on Earth with an empty backpack, no tools or credits, and basic clothing. Hand gathering and personal crafting replace the locker-issued suit and cutter sequence below. The current first milestone is documented in [Groundside first craft](../GROUNDSIDE_FIRST_CRAFT.md). The detailed older objectives, dialogue and rewards below remain historical draft material, not the implementation contract. Existing First Run progress and receipts stay intact; no full tutorial or flight gate is implemented yet.

**Revision:** 0.4 · 2026-12-14 · **Design proposal. Nothing implemented.**

Owner decisions (2026-12-14, Brad):

1. The game opens on Earth's surface, and the prologue is rewritten to
   accommodate it. The stated reason is the technology tree — the skill- and
   technology-driven advancement the game is built around has nowhere to be
   taught in the current orbital opening.
2. The ground sequence is about **researching the starter ship before going to
   space**. Reaching orbit is the payoff of the research, not a given.

This document proposes how. It changes no code, no identifier and no implemented
step. The implemented design stays in
[`story-first-run.md`](../story-first-run.md) until a revision is approved.

## Why this framing is right

The game direction's closing principle is that progression is measured by "what
players know, what they can do, what they own, what they discover and what they
have built." Opening with a licensed pilot in a leased ship contradicts every
clause of that sentence on the first screen.

Making the ship the object of the first research chain fixes it directly. The
technology tree stops being a menu the player finds later and becomes the thing
standing between them and the sky. Section 32 lists "spacecraft access" among
what a planetary onboarding should introduce; this makes access the consequence
of the other nine items on that list rather than a tenth item beside them.

It also answers an open section 37 question — the timing of complimentary
starter-ship ownership — with a reason instead of an arbitrary point: you get it
when you make it fly.

## The scale problem, and the proposal

Taken literally, building a spacecraft is the deepest chain in the game. The
direction's own illustrative example runs titanium ore → refining → refined
titanium → alloy processing → titanium alloy → precision fabrication → engine
components → aerospace assembly → propulsion system. That is a fine
mid-game arc and an impossible first hour. A new pilot asked to assemble an
airframe from ore will quit on the ore.

**Proposal: the airframe is given, the flight is earned.**

There is a grounded SunRacer at the Continental Gateway — impounded, salvaged or
written off, hull sound, drive dead. It is yours if you can make it fly. The
pilot surveys what it needs, learns what the dead component actually is,
sources and refines the material, researches the process and fabricates the one
part that returns it to service.

That keeps everything the framing is for. The technology tree is still the
literal gate to space. The first task is bounded — one component, not a
spacecraft. "Complimentary" survives in a defensible form: the ship is given,
its airworthiness is earned. The tone stays working-class, which is the whole
register of this story: you fix up a junker, you do not forge a starship. And
critically, the hull existing from step one means a broken production step
leaves a pilot stalled rather than stranded with nothing.

The alternative — the full chain from ore to airframe — is recorded as an option
below with its cost stated.

## What transfers from Dune: Awakening, and what does not

The owner cites Dune: Awakening as the source of this idea. Section 1 of the
game direction already frames it correctly — a useful gameplay reference for
active mining, construction, equipment manufacturing and research progression,
but never an asset source or a specification to copy. This section records what
was checked, so a later reader does not have to re-derive it.

**The structural fact that matters most: in Dune: Awakening, flight is not the
tutorial payoff.** The ornithopter is a mid-progression milestone. Its research
costs 300 Intel to unlock the branch plus 30 for the vehicle itself, and
community guides put it at roughly 25 hours in for an efficient player. The
early game hands you a *ground* vehicle — the sandbike — and keeps you grounded
for a long time. Research itself is deliberately gated: the game holds the
system back rather than opening it immediately.

That asymmetry is the thing to understand before borrowing. Dune can afford a
25-hour grounded ramp because Arrakis *is* the content — the ground is the game.
SpaceNova's content is twenty-nine solar systems, and the ground is the on-ramp
to them. The same gate in the same place would bury the campaign.

So there are two honest readings of "research the ship before going to space":

1. **Faithful to Dune's structure.** A long grounded early game, ship at many
   hours in, the SOL campaign sitting behind all of it. This is a different
   game from the one in `CAMPAIGN.md`, where chapters 1 through 5 are in space.
2. **Faithful to Dune's mechanic, compressed.** Discovery yields a schematic,
   research converts it to knowledge, fabrication converts knowledge into the
   part, and the part is what gets you airborne — but as a prologue-length arc
   rather than a 25-hour gate.

This document proposes (2), and the compression should be a deliberate choice
rather than an accident of borrowing.

**Worth taking:** the discovery-to-schematic-to-fabrication loop, which is
exactly what G3, G6 and G7 encode. Also Dune's character-creation choice between
a locked and an unlocked research menu — a direct and well-tested answer to the
existing "skippable for veterans" principle, letting an experienced player opt
out of paced unlocks without skipping the content.

**Worth reconsidering:** the prologue currently excludes ground vehicles, on the
grounds that feeling the carry limit is what makes a rover meaningful. Dune
orders it the other way and gives the ground vehicle early. The rover may belong
at the end of the prologue or in Chapter 1 rather than much later.

**Not to take:** base decay and offline destruction, which section 13 forbids
introducing without explicit approval; PvP zoning, which is open in section 37;
and the item-damage economics around buying used parts, which cuts against the
repair model the capability work already established.

## The shape: rewrite the presentation, extend the data

Two movements.

**Movement one — the ground (new).** The pilot equips, surveys, extracts,
refines, researches and fabricates at the Continental Gateway, and leaves Earth
in a ship they returned to service themselves.

**Movement two — the run (existing).** The nine First Run beats continue, now
beginning with a lift-off rather than an undock.

> **Corrected in revision 0.4.** This document previously proposed prepending the
> ground steps into the existing prologue. That was wrong.
> [`MISSION_DESIGN.md`](MISSION_DESIGN.md) §2 records First Run's chapter
> identifier `prologue`, step range 1–10 and reward `prologue:first_run` as
> compatibility anchors that may not be renamed, and §5 records that
> `story_progress_step_range` **requires step 1–10 for every row**. Prepending
> seven steps would have made First Run a seventeen-step chapter, broken that
> constraint, and renumbered every step existing progress points at.

The ground movement is therefore **its own chapter**, `sol.groundside`, with
seven steps that fit the existing 1–10 constraint unchanged. First Run is not
touched at all: not its identifier, steps, reward receipt, dialogue or recovery
rules. The only coupling is eligibility — `prologue` becomes available on
Groundside's completion instead of at account creation, and its step 1 still
begins with Ross offering the Mars consignment.

That satisfies section 23's preservation of step and objective identities,
progress, evidence and reward receipts, and section 32's rule that an onboarding
change must not reset existing players, remove earned ships or invalidate
campaign progress. A pilot mid-campaign keeps every receipt, and an existing
pilot never visits Earth's surface to repeat content they have already passed in
the fiction.

The full chapter design is in [Groundside](01-sol/00-groundside.md).

## Proposed ground sequence

Seven steps, each advancing only on a server-verified event, keeping the
existing principles: one prompt at a time, NPC-issued work only, skippable for
veterans.

| # | Story beat | Pilot does | Teaches | Trigger (server) | Exists today? |
| --- | --- | --- | --- | --- | --- |
| G1 | Dispatcher Ross walks you out to the grounded SunRacer; it is yours if you can fly it | Walk the Gateway, open the personal inventory | Surface movement, personal inventory, the goal | Authenticated contact with Ross and verified acceptance | Walking partly; inventory no |
| G2 | Draw environmental gear and a hand cutter from the public equipment locker | Equip the suit, take the tool | Equipment slots, owning versus wearing, what a suit is for | Items placed in slots server-side | No |
| G3 | Survey the dead drive and pull its specification plate | Inspect the ship, recover the evidence | **Discovery**: how a research opportunity appears at all | Evidence recorded against the pilot | No |
| G4 | The plate names an alloy you do not have; Ross routes you to a seam on the authorized taxi route | Travel out, cut ore until your carry capacity is full, haul it back | Surface travel, deposits, active extraction, carry limits, first mining practice | Extraction events and a capacity-bounded return | Route IDs yes; deposits no |
| G5 | Refine the ore at the Gateway's public refinery | Load input, run the process, collect output | Refining, machine input and output, metallurgy practice | Production job settled server-side | No |
| G6 | Research the drive component at the public research bench, using the plate and your refined sample | Analyze, then acquire the technology | The technology graph, eligibility, what research actually is | Technology recorded as researched | No |
| G7 | Fabricate the component, fit it, and lift off | Run the recipe, install it, fly | Fabrication, capability gating, the payoff | Manufacturing attributed, berth released, flight input received | No |

G7 hands off to existing step 1, whose trigger is unchanged.

**Reward:** a spaceworthy starter ship the pilot returned to service, the Helios
courier licence, initial standing with the Cooperative, first competency in
mining and metallurgy, and one technology researched — all of it earned.

G3 is the step worth protecting in review. It is the only place in the game that
teaches *how a research opportunity comes to exist*, and the evidence model,
hidden-branch visibility and research lifecycle all hang off it. Cutting it for
pacing would leave the technology tree feeling like a menu again.

## What this deliberately leaves out

**Base construction.** Section 32 lists it among what onboarding could
introduce. It should not be here. A base is a commitment, and land-claim limits,
shared ownership, offline vulnerability and decay are all open in section 37 — a
tutorial must not require a choice the design has not made. The prologue uses
*public* facilities throughout, which section 32 also names. Base construction
belongs where the pilot picks a career, after the campaign starts.

**Ground vehicles.** G4 uses the authorized taxi route and personal carry
capacity deliberately. Feeling the carry limit is what makes a rover meaningful
later; granting one in the tutorial spends that for nothing.

**Surface death.** Death penalties and item recovery are open in section 37, and
the existing rule — respawn at Earth, story continues from the same step — was
written for orbital death. Surface death during G1 to G7 needs its own answer
before implementation. Not chosen here.

## Consequences to weigh

**Soft-lock risk becomes existential, and this is the serious one.** When the
only route to space runs through a production chain, any broken link strands
every new account on Earth permanently. The orbital start had no such failure
mode. `PLANETARY_CIVILIZATION.md` already forbids a mandatory quest depending on
uncommissioned routes, unavailable terrain or unaffordable return travel, and
warns that global relief and a globe map do not establish safe movement, roads or
traversability. An opening chapter is the most mandatory content in the game.
Three things follow: this sequence must reuse the existing 45° N, 110° W arrival
anchor and its canonical taxi route IDs; terrain and collision verification is a
hard precondition rather than a later pass; and the design needs a stated
recovery path for a pilot whose ore, refined stock or fabricated part is lost —
the existing prologue already does this for the Mars crates, reissuing the
consignment once so a pilot cannot soft-lock.

**Supply Line loses its planetfall.** Chapter 03 is currently the first time a
pilot stands on Earth. Starting there spends that beat in the first ten minutes.
Returning to a place you left, now with standing and a ship, is a reasonable
replacement — but it is a decision, not a detail.

**Pacing.** Seven ground steps plus nine flight beats is sixteen in one sitting.
"Skippable for veterans" covers returning players and does nothing for a new
one. G4 and G5 are the compression candidates; G3, G6 and G7 are the reason the
sequence exists.

**The name.** The direction calls the complimentary craft the SunRacer.
`story-first-run.md` names the starter ship the SpaceNova and keeps it as a
deliberate nod to Space Rogue's scout class. After the rename of everything to
SpaceNova, and with the ship now being the object of the opening chapter, this
needs settling before the prose is written — the thing you research has to have
one name.

## Blocking dependencies

None of G2 to G7 can be implemented today.

| Step | Needs | Milestone |
|---|---|---|
| G1 | Personal inventory | 2 |
| G2 | Item definitions with slots; equipment categories beyond laser, generator and shield | 2 |
| G3 | Discovery evidence from a world object | 8 |
| G4 | Resource deposits with validated footprints, active extraction, carry capacity | 3 |
| G5 | Public refinery, production jobs | 6 |
| G6 | Research facilities and the research lifecycle | 8 |
| G7 | Recipes, manufacturing attribution, ship component fitting | 6 |

The skill catalog, technology graph, visibility rules and capability model these
beats rely on are implemented and tested — see
[skill progression](../SKILL_PROGRESSION.md),
[research system](../RESEARCH_SYSTEM.md) and
[capability model](../CAPABILITY_MODEL.md). Everything else above is unbuilt.

One concrete blocker sits at the front: `Core.Equipment.Catalog.inventory_bucket/1`
has three clauses and no catch-all, so an environmental suit cannot be added to
the item catalog at all. G2 waits on that one-function fix.

## Open for owner decision

1. **Airframe given, or built from ore?** Assumed here: given, with its
   airworthiness earned. The full chain is a fine mid-game arc and an impossible
   first hour.
2. **Ship timing.** Assumed here: released when it flies, at G7. A ship waiting
   at the dock lets players skip the industrial content and leaves the
   technology tree untaught, which is the reason for the change.
3. **Seven steps or compressed?** Assumed here: seven, with G4 and G5 flagged.
4. What Chapter 03 "Supply Line" becomes once planetfall is no longer new.
5. Surface death handling during the prologue.
6. The recovery path when prologue materials are lost.
7. The starter ship's name: SunRacer or SpaceNova.
8. Whether existing mid-campaign pilots see the ground sequence marked complete,
   or are offered it as optional retrospective content.
