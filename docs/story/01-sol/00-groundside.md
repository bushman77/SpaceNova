# Phase 01 · SOL — Groundside

**Chapter ID** `sol.groundside` · **Opening direction approved December 15, 2026** · **Implementation status reviewed December 22, 2026**

The pilot’s first industrial job is to make a grounded SunRacer fly. The current development playtest teaches the first part through gathering, crafting and powered extraction. Start with the [first-craft walkthrough](../../GROUNDSIDE_FIRST_CRAFT.md) for the material counts and controls.

| Stage | What the pilot does | Development status |
| --- | --- | --- |
| Arrive at Continental Gateway | Start on Earth and explore on foot. | Registration saves an Earth passenger checkpoint and provisions the starter ship at an orbital berth. The grounded recovery hull is planned. |
| Make the first tools | Gather perimeter salvage and wild fibre. Make Basic Polymer, a Basic Power Pack and a Basic Cutter. Equip the pack and select the cutter. | Implemented on the commissioned development surface. The pilot can start gathering without accepting an NPC mission. |
| Learn powered extraction | Cut a deposit, check the pack charge, then return to the settlement to recharge. Craft work wearables as needed. | Implemented in the playtest. |
| Explore research and building | Carry a Basic Research Bench into the settlement for Foundation Engineering and Basic Masonry. Place a Territorial Claim and use a Construction Projector to build. | Implemented playtest branch. Owning land is optional in the opening design. |
| Recover the SunRacer | Survey the dead drive for its specification plate, source ore, refine the alloy, research the drive, fabricate and fit the part, and obtain yard sign-off. | Story design. The complete player-facing recovery chain still needs integration. |
| Earn first flight | Fly the released hull into orbit, then receive Dispatcher Ross’s offer for First Run. | Proposed campaign handoff. First Run keeps its existing progress and rewards. |

**What still needs connecting.** The [chapter state machine](../../../apps/spacenova/lib/spacenova/story/groundside.ex) and its [tests](../../../apps/spacenova/test/spacenova/story/groundside_test.exs) model seven steps and completion at step eight. Step two still expects the older equipment-drawn event. Activating the chapter requires a crafting-aware objective, persistent once-only effects, and confirmation that the pilot reached orbit in the hull released by the yard. Surface gathering and crafting already persist their own inventory outcomes. [Current Earth registration](../../../apps/spacenova/lib/spacenova/pilot_location.ex)

**Drive research direction.** The planned recovery uses the specification plate (`drive_specification_plate`) alongside `engineering.foundation`, `materials.structural_alloys`, `energy.storage` and `sol.earth.drive_restoration`. The playable bench exercises are Foundation Engineering and Basic Masonry. [Regional progression](../REGIONAL_PROGRESSION.md) · [Starter research plans](../../../apps/core/lib/core/technology/starter_research.ex)

## Gateway crew · December 22 development playtest

This introductory sequence replaces the draft locker visit for playtesting. It teaches the tools before the proposed hull recovery. The supervisor is identified by role pending a name. The shuttle attendant works inside the Shuttle Terminal and the supervisor works inside the Freight Depot. Anika works at the Research Facility and Elias at the Inspection Office. Elias checks a mining record here, without exposing his later Supply Line dialogue.

| Job | Accept at | Finish at | Evidence and recovery |
| --- | --- | --- | --- |
| Report to the Yard | Earth Shuttle Attendant | Yard Supervisor | Check in on foot. The free return trip remains available. |
| Tool Check | Yard Supervisor | Anika Rao | Show a working cutter in either hand and a charged power pack. Existing equipment counts. Return after equipping or recharging. |
| First Cut | Anika Rao | Elias Mercer | Complete a new powered granite or iron ore extraction after acceptance. A loose stone or interrupted cut cannot qualify. The pilot keeps the materials. |

Each turn-in is explicit. Reopening dialogue or reconnecting resumes the current job. The final sign-off is recorded once under `sol.groundside.gateway`. No credits, ship release, land requirement or campaign unlock. Play through the four buildings before extending the story.

## Original mission draft · December 14, 2026

The remaining sections preserve the proposed mission IDs, dialogue, evidence, rewards and recovery rules for authoring. The December 15 opening supersedes the locker-issued suit and cutter in M1. The prerequisites, mission offers and First Run gate below describe the draft campaign. Detailed mission approval and an end-to-end playthrough are still pending.

Written against [MISSION_DESIGN.md](../MISSION_DESIGN.md) §11. Direction from
[prologue revision](../PROLOGUE_EARTH_START.md); it ends where
[First Run](../../story-first-run.md) begins.

## Why this is a separate chapter, not extra steps in First Run

This matters more than it sounds and it constrains everything below.

`MISSION_DESIGN.md` §2 records that First Run's chapter identifier `prologue`,
step range 1–10, and reward identifier `prologue:first_run` are compatibility
anchors, that step 10 means complete, and that none may be renamed. §5 records
that `story_progress_step_range` **requires step 1–10 for every row**, and warns
against assuming arbitrary chapter lengths.

So the earlier proposal to prepend seven steps into the prologue was wrong: it
would have made First Run a seventeen-step chapter, violated the existing
constraint, and renumbered every step a pilot's progress already points at.

Groundside is therefore its own chapter with its own identifier and **seven
steps, which fit the existing 1–10 constraint unchanged**. First Run is not
touched at all — not its ID, steps, reward receipt, dialogue or recovery rules.
The only coupling is eligibility: `prologue` becomes available on Groundside's
completion rather than at account creation.

Chapter *numbering* is deliberately not changed. `01-sol/README.md` lists First
Run as 00, and renumbering it would contradict the anchors above. Groundside is
listed by name ahead of it. Display labels may be revisited later — §9 permits
display text to evolve without changing identity — but no identifier moves.

## Narrative purpose and ending lead

**Purpose:** teach the industrial half of the game — personal inventory,
equipment, extraction, refining, research and fabrication — by making it the
only route off the ground, and establish the register before any plot exists.
A pilot who finishes Groundside has built something, knows how they built it,
and owns a ship because of it.

**Ending lead:** the hull flies. Dispatcher Ross has watched a stranger turn a
write-off into a working craft and offers them a real run: three crates to Mars.
That is First Run step 1.

**Tone:** no mystery, no conspiracy, no stakes beyond the work. The leak, the
Directorate and the Fractured Passage do not exist yet as far as this chapter is
concerned. Groundside is a trade yard, a dead drive and a long afternoon.

## Prerequisites

A pilot with no SOL story progress. Groundside is the entry point for new
accounts.

**Existing pilots do not play it.** Anyone with a `prologue` progress row — at
any step, paused, failed or complete — has already passed this point in the
fiction. Their Groundside state must read as satisfied without granting its
rewards, and they must never be sent to Earth's surface to repeat it. §32 of the
game direction forbids an onboarding change resetting existing players, removing
earned ships or invalidating campaign progress. See *Compatibility*.

## Established contacts, locations and new actors

| Contact | Status | Role here |
| --- | --- | --- |
| Dispatcher Halden Ross | Existing in First Run as Helios dispatch on ship comms | Issues all three assignments by comms; the through-line voice |
| Earth Shuttle Attendant (`return_shuttle`) | Exists per [planetary civilization](../PLANETARY_CIVILIZATION.md) | Operates the lift to orbit at chapter completion |
| Yard supervisor *(new, placeholder)* | **Proposed** | Local authority at the Gateway: hands over the hull, signs off the fit |

**Location:** Continental Gateway, Earth, at the existing 45° N, 110° W arrival
anchor and its canonical taxi route identifiers. No new site is authored.
Per `PLANETARY_CIVILIZATION.md`, intended access does not authorize entry: every
facility this chapter uses is an implementation dependency, not an existing one.

Only one new NPC is proposed. §4 permits new actors "only where the chapter
genuinely needs a local role"; a remote dispatcher cannot physically hand over a
hull or inspect a fitted part, so one on-site authority is required. Ross
carries everything else.

## Knowledge boundaries and evidence provenance

Ross is Helios dispatch. He knows crew shortages, hull write-offs and what a
courier must be able to do unaided. **He does not know anything about navigation
data, route leaks or who buys them** — that is the revelation ladder of First
Run and Leaked Routes, and nothing here may anticipate it.

The yard supervisor knows this yard: which hulls are written off, what the
public facilities can make, what the alloy is called locally. Nothing beyond it.

| Evidence | Source | Meaning | Persists after death? | Transferable? | If source unavailable |
| --- | --- | --- | --- | --- | --- |
| `drive_specification_plate` | Authoritative world object on the derelict's drive housing | A record of what the dead component was: the discovery that makes the research opportunity visible | Yes — it is a record, not cargo | No, for this chapter | Re-surveyable at the hull; the hull is persistent and cannot be destroyed during Groundside |

The plate is explicitly a knowledge record, following First Run's precedent
where `data_chip` is "a verified navigation record recovered from the surrender,
**not** a physical inventory item."

## Missions

Three separately accepted assignments. §3 forbids one conversation accepting
every future assignment, and the three map to the three things being taught:
equipment and discovery, extraction and refining, research and fabrication.

---

### M1 — `sol.groundside.take_the_hull`

**Issuer:** Dispatcher Halden Ross, by comms, on first login.
**Offer:** Helios has a write-off sitting in the Gateway yard — a SunRacer with
a sound hull and a dead drive. Nobody is going to pay to fix it. It is the
pilot's if they can make it fly, and Ross will walk them through what that
takes. No pay, no obligation, no ship if they fail.

**Acceptance:** explicit dialogue acceptance with Ross. Revalidated server-side.

| # | Objective ID | Pilot action | Authoritative trigger | Owning component |
| --- | --- | --- | --- | --- |
| 1 | `.reach_the_yard` | Walk to the yard and look the hull over | Authoritative surface position within the yard footprint, correct pilot | Surface movement / footprint validation |
| 2 | `.draw_equipment` | Draw an environmental suit and a hand cutter from the public locker; equip the suit | Items placed in the pilot's slots server-side | Inventory / equipment (dependency) |
| 3 | `.survey_the_drive` | Cut the housing open and recover the specification plate | Evidence `drive_specification_plate` recorded against the pilot | Evidence recording (dependency) |

**HUD text, in order:** "Walk out to the yard." · "Draw a suit and a cutter from
the locker." · "Open the drive housing and find out what died."

**Dialogue — Ross, on acceptance:**
> "There's a SunRacer in the Gateway yard with your name on it, in the sense
> that nobody else wants it. Hull's fine. Drive's a paperweight. Company wrote
> it off two years ago and it's been taking up a berth ever since.
>
> Here's the deal, and it's the only one I've got. Make it fly and it's yours.
> I'll tell you what you need to know. I won't do any of it for you, and I'm not
> paying you to learn. Suit up first — that yard is not a nice place to stand
> around in without one."

**Dialogue — Ross, on recovering the plate:**
> "Specification plate. Good. That tells you what the part was, which is further
> than most people get before they start guessing. Read what alloy it wants."

**Rewards:** none. M1 grants knowledge and equipment only.

**Failure and recovery:**

| Situation | Behaviour |
| --- | --- |
| Pilot dies | Respawn at the Gateway transit point. All progress and equipment retained. **No material loss during Groundside** — see *Open decisions*. |
| Equipment lost or discarded | The public locker reissues without limit. A tutorial must not be soft-lockable on a free item. |
| Plate lost | Cannot be. It is a knowledge record, retained through death and disconnect. |
| Disconnect | Durable progress restores to the current objective. No runtime staging is involved in M1. |

**Completion:** plate recorded. M2 becomes eligible and Ross hails.

---

### M2 — `sol.groundside.source_the_alloy`

**Issuer:** Ross, by comms, triggered by M1 completion.
**Offer:** the plate names an alloy the yard does not stock. There is a seam on
the authorized taxi route out of the Gateway. Cut it, bring it back, refine it.

**Acceptance:** explicit dialogue acceptance.

| # | Objective ID | Pilot action | Authoritative trigger | Owning component |
| --- | --- | --- | --- | --- |
| 4 | `.reach_the_seam` | Take the authorized route to the deposit | Authoritative arrival within the deposit's validated footprint | Surface transit / deposits (dependency) |
| 5 | `.extract_ore` | Cut ore until carry capacity is full | Verified extraction events against the deposit, pilot present and in session | Active extraction (dependency) |
| 6 | `.refine_the_ore` | Return and run the public refinery | Production job settled server-side, output in the pilot's inventory | Production jobs (dependency) |

**HUD text:** "Take the route out to the seam." · "Cut ore until you're full." ·
"Run it through the public refinery."

**Dialogue — Ross, on offer:**
> "Yard doesn't stock that alloy. Nobody does, down here — it's cheaper to ship
> finished parts than keep stock for a hull this old.
>
> There's a seam about twenty minutes out on the taxi route. Cut what you can
> carry. You'll notice you can't carry much; that's not a bug, that's a person
> with a hand tool. Bring it back and put it through the public refinery. Read
> the readout while it runs. That's the part most people skip and then wonder
> why their alloy comes out wrong."

**Rewards:** no credits, no items beyond the refined output. First practice
recorded in **mining** and **metallurgy** — competency only, no level change,
since no advancement curve is approved.

**Failure and recovery:**

| Situation | Behaviour |
| --- | --- |
| Ore lost, dropped or sold | Return to the seam and cut more. The deposit does not deplete during Groundside. Unlike First Run's one-reissue crates, the source itself is the recovery path, so no reissue limit is needed. |
| Refining interrupted | Job state recovery is an implementation dependency. The design requirement: an interrupted job either completes or returns its inputs. Inputs must not vanish. |
| Pilot dies carrying ore | No loss during Groundside. |
| Disconnect mid-extraction | Extraction stops, per §12's prohibition on offline mining. No retroactive yield on reconnect. Progress holds at objective 5. |

**Completion:** refined alloy in inventory. M3 eligible.

---

### M3 — `sol.groundside.make_it_fly`

**Issuer:** Ross by comms; hand-in with the yard supervisor on site.
**Offer:** the alloy is not the part. The pilot has to learn the process before
they can make one.

| # | Objective ID | Pilot action | Authoritative trigger | Owning component |
| --- | --- | --- | --- | --- |
| 7 | `.research_the_component` | Analyze the plate and sample at the public research bench; acquire the technology | Technology recorded as researched for this pilot | Research lifecycle (dependency) |
| 8 | `.fabricate_and_fit` | Fabricate the component and install it; supervisor signs it off | Manufacturing attributed to this pilot, validated dialogue with the supervisor | Recipes / fabrication (dependency) |
| 9 | `.lift_off` | Board and leave the surface | Flight control input received with throttle and rotation, correct pilot and craft | Flight (exists) |

Nine steps are listed; **seven are story steps** persisted against the chapter
(objectives 1–8 collapse to seven persisted steps, since `.fabricate_and_fit`
is one step with a two-part trigger). Objective 9 commits chapter completion.
The count is kept at or under ten deliberately, so the existing
`story_progress_step_range` constraint needs no migration.

**HUD text:** "Work out how the part is made." · "Build it and fit it." ·
"Take her up."

**Dialogue — Ross, on the research objective:**
> "You've got the alloy and you've got the plate. You still can't build the
> thing, because you don't know how it goes together. That's what the bench is
> for. Analyze both, and when it clicks you'll know it — you'll be able to make
> the part instead of looking at it."

**Dialogue — yard supervisor, on sign-off:**
> "Huh. Seated properly, too. I've had certified fitters do worse.
>
> She's yours. Berth fees are yours now as well, so I'd get her off my pad."

**Dialogue — Ross, closing the chapter:**
> "That's a ship you built, more or less. Don't get sentimental, it's still a
> SunRacer.
>
> Now — I've got three crates of medical supplies that need to be on Mars, and
> a berth that needs clearing. Interested?"

**Durable effects and rewards:**

| Reward ID | Effect |
| --- | --- |
| `sol.groundside:airworthy` | The hull is released to the pilot as their ship and berth assignment recorded |
| `sol.groundside:first_fabrication` | Manufacturing attribution for the component, as the pilot's first built item |

**Deliberately *not* granted here: the Helios courier licence, credits, or
Helios standing.** Those are First Run's existing settlement under receipt
`prologue:first_run` — 500 credits, the licence flag and +5 Helios standing —
and duplicating any of them would double-grant an existing reward. Narratively
this is also the better split: Groundside gets you a ship, First Run earns you
your wings.

**Failure and recovery:**

| Situation | Behaviour |
| --- | --- |
| Fabrication fails for want of materials | Return to the seam. No limit. |
| Component lost before fitting | Refabricate; the technology is already researched and research is never revoked. |
| Pilot dies before sign-off | Respawn at the Gateway. Progress and the fabricated part retained. |
| Disconnect after fabrication, before fit | Durable progress holds at step 8; the part is in inventory. |
| Berth release fails after the story step commits | Per §7, a committed step must not assume a runtime effect succeeded. The active objective must remain recoverable and the release retried. |

**Completion:** lift-off verified → `sol.groundside` complete → `prologue`
becomes eligible → Ross offers First Run step 1 unchanged.

## Chapter completion and the gate into First Run

| | |
| --- | --- |
| Completion condition | Step 7 committed and lift-off verified |
| Grants | A ship, a berth, first mining and metallurgy practice, one researched technology, one manufacturing attribution |
| Does not grant | Courier licence, credits, faction standing — all First Run's |
| Next eligible | `prologue` step 1, unchanged |

## Compatibility

| Case | Required behaviour |
| --- | --- |
| Existing pilot, `prologue` complete | Groundside reads satisfied. No rewards granted, no surface visit, no ship change. |
| Existing pilot, `prologue` in progress or paused | Same. The chapter they are inside must continue under its original rules. |
| Existing pilot who already owns ships | Untouched. `sol.groundside:airworthy` is never issued retroactively. |
| New pilot | Groundside is the entry point; `prologue` is ineligible until it completes. |
| Rollback | Removing Groundside must leave `prologue` eligible for pilots who had not started it, and must not strand anyone mid-Groundside. |

Per §9, completed missions must not become incomplete because a new chapter was
published, and existing pilots must be verified at early, middle, paused, failed
and completed prologue states before deployment.

## Implementation dependencies

**Nothing in this chapter can be implemented today.** Named rather than assumed,
per §6.

| Dependency | Needed for | Status |
| --- | --- | --- |
| Chapter selection in `SpaceNova.Story` | Any second chapter at all | `SpaceNova.Story` is hardcoded to Prologue for progress lookup, locking, transitions, topics, completion, public state and scenes |
| Pure `SpaceNova.Story.Groundside` transition module | Steps 1–7 | Does not exist; follows the Prologue pattern |
| Personal inventory and equipment slots | Objective 2 | Milestone 2 |
| Item definitions with slots and categories | Objective 2 | Milestone 2. **`Core.Equipment.Catalog.inventory_bucket/1` raises on any category beyond laser, generator and shield, so an environmental suit cannot exist yet** |
| Evidence recording from a world object | Objective 3 | Milestone 8 |
| Resource deposits with validated footprints | Objectives 4–5 | Milestone 3 |
| Active extraction and carry capacity | Objective 5 | Milestone 3 |
| Public refinery and production jobs | Objective 6 | Milestone 6 |
| Research bench and research lifecycle | Objective 7 | Milestone 8 |
| Recipes and manufacturing attribution | Objective 8 | Milestone 6 |
| Surface facility placement and interaction anchors | Objectives 2, 6, 7, 8 | Facility placements are nil; intended access does not authorize use |
| Verified terrain, collision and return route at the anchor | Objectives 1, 4 | **Hard precondition.** See *Risk* |

Already implemented and tested: the skill catalog, the technology graph with
validation, server-side visibility, and the capability model that gates
fabrication on technology, competency and facility. See
[skill progression](../../SKILL_PROGRESSION.md),
[research system](../../RESEARCH_SYSTEM.md),
[capability model](../../CAPABILITY_MODEL.md).

## Risk

`PLANETARY_CIVILIZATION.md` forbids a mandatory quest depending on
uncommissioned routes, unavailable terrain or unaffordable return travel, and
warns that global relief and a globe map do not establish safe movement, roads
or traversability.

Groundside is the most mandatory content in the game: it is the only route to
orbit for every new account. If collision, ground support or the return route
fail at the Gateway, **every new pilot soft-locks and the game is unplayable for
new accounts.** Terrain verification at 45° N, 110° W is a precondition of
implementation, not a later pass, and objectives 1 and 4 must not be enabled
before it passes.

## Test cases

Pure transition tests: valid 1→7 progression; out-of-order and repeated events
ignored; wrong-pilot events rejected; prerequisites enforced; pause and resume;
completion once only.

Persistence tests: row locking; duplicate and concurrent events; atomic
settlement; `sol.groundside:airworthy` issued exactly once; an existing
`prologue` row reading Groundside as satisfied; reconnect mid-chapter.

Integration tests: locker access validated by location; extraction refused
outside the footprint and on disconnect; refinery and bench access validated;
fabrication refused without the researched technology, the competency or the
facility; two pilots at different stages; client spoofing of evidence,
manufacture or completion rejected.

Compatibility tests: pilots at early, middle, paused, failed and complete
prologue states; `prologue` steps 1–10 and `prologue:first_run` unchanged.

Manual playthrough: new account through lift-off into First Run step 1; a death
and a disconnect at each mission; verification that an existing pilot's prologue
is untouched.

## Open decisions

1. **Approval of this chapter.** Nothing may be implemented without it.
2. **Surface death during Groundside.** Proposed: no material loss, scoped to
   this chapter, pending the global §37 decision on death penalties. The
   prologue should not be where that precedent is set by accident.
3. **The yard supervisor** — the one new NPC. Name, and whether an existing
   contact could cover the role instead.
4. **The ship's name.** Written here as SunRacer per the owner's phrasing; the
   direction calls the complimentary craft the SunRacer while
   `story-first-run.md` names the starter ship the SpaceNova as a deliberate
   Space Rogue nod. The hull the pilot rebuilds needs one name.
5. **Chapter numbering and display labels** in `01-sol/README.md`.
6. Whether the specification plate is tradeable. Proposed: no, for this chapter.
7. Whether veterans may skip Groundside, and whether that follows First Run's
   pause-not-completion rule or Dune's locked/unlocked research choice.

## Approval record

| Date | Decision |
| --- | --- |
| 2026-12-14 | Owner directed an Earth-surface start and research-before-space framing; this draft written against it. **Not reviewed.** |
| 2026-12-15 | Empty-backpack opening and hand crafting approved. The original locker sequence is superseded. |
