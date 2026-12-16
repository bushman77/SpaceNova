# SpaceNova — Passage clearance: researching the first crossing 

> December 16 regional update: `passage_transit` and `sol.passage_calibration` now exist as server-side research definitions, requiring cross-planet SOL knowledge and verified evidence. The live clearance gate remains unimplemented. See [regional progression](REGIONAL_PROGRESSION.md) for the campaign integration; existing campaign and physical crossing checks remain separate.

**Revision:** 0.1 · 2026-12-14 · **Design proposal. Nothing implemented.**

Owner direction (2026-12-14, Brad): SOL is the first phase and it starts on
Earth; pilots range across other SOL bodies during it; and eventually, within
SOL, they must **research wormhole travel**. That research is what stops anyone
crossing to another star system too early — backed by the softer deterrent that
enemies beyond SOL are tougher.

This note records how that lands against what already exists. It changes no
code, no chapter identifier and no implemented step.

## This is the existing structure, with one real change

Almost all of it is already designed, which is worth stating plainly before
anything is rewritten:

- `01-sol/README.md` already places SOL as "the first complete campaign" with
  chapters 00 First Run through 05 The Gateway, where chapter 05 is literally
  titled "Earn passage clearance".
- `interstellar-navigation.md` already states that "production wormhole
  discovery and transit are locked until a future server-owned campaign
  completion event grants access", and that First Run alone does not grant it.
- `CAMPAIGN.md` already gives SOL's objective as recovering "evidence and an
  authenticated passage calibration record linked to Alpha Centauri. Earn SOL
  completion and clearance for the first crossing."
- The campaign is called *The Fractured Passage*, and its premise is that
  "every civilization depends on the passages between the stars. Someone has
  learned how to control them."

So chapter numbering does not move and no identifier changes. **The one real
change is what kind of gate chapter 05 is:** currently a server-owned campaign
completion event, proposed instead as a research requirement.

## The lore already makes it a knowledge gate

This is the part that makes the change cheap rather than disruptive.
`CAMPAIGN.md` establishes that the passages **predate human expansion** —
surveyors discovered how to chart them and engineers developed beacon technology
to stabilize approach and exit conditions. Nobody builds a wormhole. And the
Resonance Array works only when "it has calibration data from the network."

So the thing a pilot researches is not wormhole construction. It is **how to
cross one and survive**: charting, approach and exit stabilization, calibration.
That is already what the fiction says the knowledge is, and it is far more
grounded than inventing a drive.

It also means SOL's existing objective — recover an authenticated passage
calibration record — is already *discovery evidence* in exactly the sense the
research system uses. The record reveals the research opportunity; researching
it is a separate act. No new mechanism is required.

## Proposed shape

A technology node, `passage_transit` (working id), whose prerequisites converge
from several SOL disciplines rather than sitting at the end of one ladder:

```text
SOL foundational knowledge
    ├── Precision electronics ──┐
    ├── Energy systems ─────────┤
    └── Navigation ─────────────┤
                                ↓
            Passage transit research
      (evidence: authenticated calibration record)
                                ↓
              Clearance for the first crossing
```

This is the single best use of the technology graph in the game. The gate is not
a level and not a quest flag — it is a genuine convergence, which is exactly
what sections 19 and 21 describe when they call for cross-disciplinary and
cross-system dependencies. Chapters 01 to 04 stop merely *preceding* the gate
and start *feeding* it: each one is where some of the required knowledge and the
required evidence actually live.

The node is `hidden: true` until the pilot holds the calibration record, so an
unexplored branch cannot be read off a client payload — the visibility rules
already enforce that server-side.

## The decision this forces

Sections 27 and 37 leave "alternative interstellar passage clearance" explicitly
open, and this proposal collides with it directly. Two rules point opposite ways:

- Section 27: "The campaign provides narrative direction but should not become
  the only meaningful gameplay path." → research alone should suffice.
- `interstellar-navigation.md`: locked until a "server-owned campaign completion
  event." → the campaign should be required.

**Proposed resolution: gate on the evidence, not on the quests.** The research
requires a calibration record that exists only at specific places out in SOL —
the clandestine research site and the outer-system traffic that chapters 01 and
04 already send pilots to. A pilot who never accepts a mission can still get
there and still get the record. What they cannot do is skip *going*.

That satisfies both rules. The campaign stops being the only path, while the
crossing still cannot be reached from a workbench on Earth.

### A consequence worth having

If the calibration record is evidence, and section 26 already lists
"authenticated research data" among legitimate quest rewards, then the record
can be **traded between players**. For a campaign whose premise is that someone
is trying to control who can leave, a black market in passage calibration is
close to ideal: the first crossing becomes something a player can sell.

Section 25 constrains this correctly and for free. A pilot who buys a
calibration record receives the *discovery*, not the *knowledge* — exactly as
buying a component never confers manufacturing competency. Purchase reveals the
research opportunity; the research is still theirs to do, at a facility, with
the competencies. The capability model already enforces that separation, so no
new rule is needed.

## On tougher enemies beyond SOL

A sound soft deterrent, and permitted as stated. Section 4 forbids "enemy
scaling based exclusively on character level" — difficulty attached to *place*
is a different thing and is fine. Alpha Centauri being dangerous because of what
is there, rather than because of a number on the pilot, is the correct form.

Worth keeping it a deterrent rather than a second hard gate. One hard gate
(research) plus one soft one (danger) reads as a frontier. Two hard gates read
as a corridor.

## Not decided here

1. Whether research alone clears passage, or research plus a campaign event.
   **Proposed: evidence-gated, as above.**
2. Whether calibration records are tradeable.
3. The actual prerequisite set and discipline mix for `passage_transit`.
4. Whether each later system needs its own passage research, or whether the
   first crossing generalizes. Section 21 warns against every new system merely
   supplying a stronger version of the last, which argues against repeating this
   gate twenty-eight times.
5. Whether a pilot who loses the record can recover it.

## Dependencies

The technology graph, evidence model, server-side visibility and capability
separation this relies on are implemented and tested. What is missing is the
research lifecycle (milestone 8), research facilities (milestone 6), and live
interstellar transit — `interstellar-navigation.md` records that the paired
mouth catalogue exists as pure server-side logic with no runtime integration,
Atlas changes, tunnel renderer or production unlock.

Nothing here should be implemented before chapter 05 is written and the
decisions above are made.
