# Phase 01 — SOL · Chapter 03: Supply Line

**Design revision:** 0.2 · 2026-12-04
**Status:** owner-approved narrative direction and planetary expansion; detailed settlement, dialogue and event contract draft for review. Design only. No implementation or gameplay unlock. Implement and playtest Following the Money first.
**Previous:** [Following the Money](02-following-the-money.md) · **Next:** Beyond the Frontier (outline in [CAMPAIGN.md](../CAMPAIGN.md)).

Follow [MISSION_DESIGN.md](../MISSION_DESIGN.md), [CAMPAIGN.md](../CAMPAIGN.md) and [CHARACTERS.md](../CHARACTERS.md). New local contact details, reward amounts and runtime mechanisms below are proposals, not established features.

## 1. Narrative purpose

Chapter 2 established that an undisclosed purchaser obtained standing schedule access from three operators and that Mercury's operational log contains an exercised authorization associated with an onward Jovian handling instruction with no matching refinery dispatch. It did not establish that the shipment existed, that the Jovian contractor was paid, or who leaked the pilot's route.

Chapter 3 tests the physical side of that discrepancy. A proposed Earth-origin freight declaration associated with the registered contractor provides an independent consignment reference at [Continental Gateway](../planets/earth/CONTINENTAL_GATEWAY.md). This is a legitimate administrative lead, not evidence that freight moved or that Earth is responsible. The pilot establishes that military-grade equipment is moving under misleading freight declarations, that a Jovian handling contractor is involved in an undocumented onward transfer, and that freight is routed toward an outer-system corridor outside the declared delivery chain. No one can yet say what the equipment is ultimately for.

The chapter returns to Mara Venn's First Run inspection of military-grade damage. The equipment class is consistent with her original assessment, but the specific supplier of Corsair-17 remains unproven. This is an evidentiary connection, not a culprit reveal.

**Player experience:** technical investigation, a surface freight-record visit, close observation of freight traffic, and physical route verification. Do not repeat the investigate / two destinations / mandatory raider fight / return template. No mandatory combat, escape objective, or new generalized freight economy in this chapter.

**Regional research integration (December 16):** Preserve the three existing mission IDs, evidence boundaries and rewards. A later authored technical annex can compare certified regional corrosion, thermal and power requirements against the freight classifications, without identifying the supplier or granting research. See [Regional progression](../REGIONAL_PROGRESSION.md). No existing quest or receipt is changed.

## 2. Cast and locations

| Contact | Location and authority |
| --- | --- |
| Juno Rook | Existing Green Starbase Mission Office; offers M1/M2, reconciles final evidence |
| Tarek Sol | Existing Trade Exchange; provides authored contractor directory extract |
| Mara Venn | Existing repair bay; compares declared equipment classifications against the First Run inspection. Does not install or grant equipment |
| Elias Mercer | Proposed permanent freight inspector, Continental Gateway on Earth; certifies an Earth-origin declaration and handling discrepancy, not actual movement |
| Local freight contact | Proposed authenticated ship-comms contact at a verified Jovian handling location; issues M3 on Juno's authority after M2 settlement. Identity, faction and exact location require review |
| Scoped freight transport | Proposed neutral private mission contact with a server-authored manifest and route; not a replacement for shared traffic |

Use actual supported SOL waypoints for belt and Jovian traffic; confirm identifiers and travel paths from the live catalogue before implementation. Do not assume a dockable Jovian station or belt interior exists. Local contact uses the precedent of Nadia's destination-authorized ship comms, not a new station.

All permanent NPCs remain in their existing locations, with baseline topics and services available independently of chapter progression. The contractor's exact name and corporate affiliation are intentionally not fixed in this draft.

## 3. Evidence and revelation boundaries

| Evidence key | Verified source and conclusion |
| --- | --- |
| `contractor_registry` | Tarek's directory extract correlates the handling point and contractor identity from Orin's log with belt/Jovian freight references. Registration is not proof of guilt. |
| `equipment_assessment` | Mara compares equipment classifications with First Run damage findings; some declared industrial equipment is consistent with military-grade emitter hardware. No serial match or proof of Corsair's supplier. |
| `earth_freight_declaration` | Elias certifies the matching declared consignment reference and inconsistent handling requirements from independently retained Earth records. Does not prove actual contents, movement, guilt or final destination. |
| `freight_observed` | Owned scoped transport observed through a server-verified encounter at the designated belt waypoint. The actual vessel, cargo record and route reference exist; not a client screenshot or assertion. |
| `manifest_discrepancy` | Authenticated local freight contact confirms the observed consignment's declared destination and classification disagree with independent handling records. The associated authenticated extract confirms the military-grade equipment classification, not merely a suspicious label. |
| `onward_route_verified` | Server verifies the pilot observed the matching scoped freight transfer and its outgoing route at the Jovian waypoint. The route points toward an outer-system corridor, not the final facility or purpose. |
| `supply_case_delivered` | Juno receives the assembled evidence and acknowledges its limitations. |

Authored evidence is selected server-side, durable and per-pilot. No cargo slots, transferable item, trade value, or generalized live manifest database. No unique serial match to Corsair-17, attribution of the route leak, unmasking of the purchaser, named wider organization, novel technology reveal, explanation of the operation, or system unlock.

Helios dispatch, the Solar Merchant League and Green Starbase all remain plausible. A contractor in the directory is not necessarily complicit; an individual may be unaware of a compromised contract.

## 4. Mission sequence

Three separately accepted, nonrepeatable main-story missions. **Proposed rewards:** 400 / 600 / 800 credits (1,800 total), subject to economy review; no fees, equipment, standing, trade changes or clearance.

| Mission ID | Display title | Issuer | Completion |
| --- | --- | --- | --- |
| `sol.supply_line.unlisted_freight` | Unlisted Freight | Juno | Report Tarek, Elias and Mara's findings |
| `sol.supply_line.ghost_consignment` | Ghost Consignment | Juno | Verify the consignment at the Jovian local contact |
| `sol.supply_line.missing_destination` | The Missing Destination | Local freight contact on Juno's authority | Verify onward transfer and deliver findings to Juno |

Eligibility requires completed `sol.following_money` step 10, all its evidence and three unique receipts. No automatic acceptance or staging; existing sandbox activity remains available.

## 5. M1 — Unlisted Freight

**Juno:** "Dask gave us a contractor and a handling point, not a shipment. Tarek can tell you what that contractor is registered to handle. The contractor has records at Continental Gateway on Earth. Dock at the Earth Forward Refinery and take the passenger shuttle. Ask the freight inspector for the matching declaration, then take the equipment classifications to Mara. I want to know whether we're looking at the same kind of hardware that nearly killed you."

**Tarek:** "The handling point is registered. These references show freight coming through the belt and Jovian lanes. On paper it's industrial equipment. The Earth administrative reference gives you an independent place to ask about the consignment. That's all the directory can tell us."

**Elias Mercer (proposed):** "I can certify the declaration and the handling requirements associated with it. They don't agree. Here is the consignment reference. I cannot tell you what was actually loaded or where it went after leaving our jurisdiction."

**Mara:** "I remember the emitter damage on your SpaceNova. Some of these classifications overlap with military-grade hardware. That doesn't tell me who built the weapons that hit you. It tells me what to look for in an actual shipment record."

**Juno:** "Then let's establish whether the freight exists."

| Objective | Verified trigger | Effect |
| --- | --- | --- |
| `accept_unlisted_freight` | Exact eligible offer, authenticated Juno station/room/range, under lock | M1 accepted |
| `collect_contractor_registry` | Validated Tarek topic and station proximity | Record registry |
| `collect_earth_freight_declaration` | Accepted M1, registry flag, server-owned Earth surface pose within the approved facility interaction range, exact Elias topic and identity | Record independent declaration |
| `assess_equipment` | Validated Mara topic, registry, Earth declaration and First Run inspection flags | Record technical assessment |
| `report_unlisted_freight` | Valid Juno topic, all three M1 evidence flags present | M1 complete, one receipt, M2 eligible |

## 6. M2 — Ghost Consignment

**Juno:** "Follow the consignment reference from Earth's declaration, not a suspect. Find the freight contact in the belt, record its declared movement, then compare that with the handling record in the Jovian lanes. Don't attack anyone on our behalf."

The transport is a neutral scoped contact. Reuse private contact staging and authorized interaction where possible. Observation is an authenticated local hail/inspection event with server-confirmed encounter identity, location and attempt ownership. It is not a new scanner mechanic or an invitation to steal cargo. The transport's record is a declaration, not automatically a true description.

At the Jovian handling point the local freight contact authenticates an independent extract for the same consignment, including the military-grade equipment classification and the mismatch between declared delivery and onward handling instruction.

**Local contact (draft):** "The declared destination and our handling instruction don't agree. The equipment category on the attached handling record isn't the one on the declaration either. I can certify that discrepancy. I can't tell you who ordered the change."

| Objective | Verified trigger | Effect |
| --- | --- | --- |
| `accept_ghost_consignment` | Validated Juno offer and M1 receipt | M2 accepted, authorize owned belt contact |
| `observe_freight` | Correct SOL belt waypoint, owned scoped contact and verified hail/inspection interaction | Record declaration, retire observation attempt safely |
| `verify_manifest` | Correct Jovian waypoint and idle local contact, exact topic and prior evidence | Record discrepancy; complete M2 once; M3 offered locally |

## 7. M3 — The Missing Destination

**Local contact (draft):** "The onward handling record points away from the declared delivery. If you can confirm where the freight goes next, your liaison will have something more useful than my suspicions. Rook authorized the assignment."

Use a fresh private neutral transfer contact, correlated to the M2 consignment by a server-authored reference. The pilot observes a prescribed outgoing route event in the Jovian corridor. This is evidence of physical freight movement, not simply another NPC telling the pilot a destination.

The implementation must identify authoritative navigation events and a recoverable observation window using existing facilities where possible; if the engine cannot represent that event yet, implement only a narrow scoped observation producer, not a generalized live convoy simulation. Do not require high-speed pursuit, physical boarding, stealth detection, or an unwinnable fight. No encounter is staged until explicit M3 acceptance.

**Juno final debrief:** "We have a declaration, an independent handling record, and a verified movement that doesn't match the declared delivery. Military-grade equipment is being forwarded along an undeclared route. We don't know what waits at the other end, or who's paying for it. That's where we look next."

| Objective | Verified trigger | Effect |
| --- | --- | --- |
| `accept_missing_destination` | Validated local offer, exact waypoint, M2 receipt, under lock | M3 accepted, authorize transfer contact |
| `trace_onward_route` | Owned transfer attempt, correct consignment, verified ordered server route observations | Commit onward route evidence, clear scoped contact |
| `deliver_supply_case` | Validated Juno topic, all chapter flags present | Complete M3 once, step 10 |

Chapter 4 lead: an outer-system corridor worth investigating with Survey Consortium and Outer Rim Trading Guild contacts. No final facility, experiment identity or operational purpose established here. The campaign's single unwinnable encounter remains in Chapter 4.

## 8. Progression and persistence

Proposed key: `sol.supply_line`. Preserve previous chapter rows, flags and receipts unchanged. Every step is within the existing 1–10 constraint.

| Step | State | Authoritative transition |
| ---: | --- | --- |
| 1 | Eligible, M1 offer | Juno acceptance -> 2 |
| 2 | M1 active, Tarek | Registry -> 3 |
| 3 | M1 active, Earth inspector, Mara then Juno | Earth declaration flag, assessment flag, then Juno report + M1 receipt -> 4 |
| 4 | M1 complete, M2 offer | Juno acceptance -> 5 |
| 5 | M2 active, belt observation | Owned contact observation -> 6 |
| 6 | M2 active, Jovian verification | Local manifest verification + M2 receipt -> 7 |
| 7 | M2 complete, local M3 offer | Local acceptance -> 8 |
| 8 | M3 active, trace transfer | Verified ordered route observation -> 9 |
| 9 | M3 active, Juno debrief | All evidence + M3 receipt -> 10 |
| 10 | Chapter complete | No additional payout or unlock |

Step 3 contains ordered Earth declaration and assessment flags and a subsequent hand-in; it does not need an eleventh step. Stable mission reward identities, atomic transactions, explicit acceptance and idempotent retries follow the existing contract.

## 9. Recovery and multiplayer

- Decline leaves the offer available; M3 contact must remain reachable at its established location.
- Wrong contact, waypoint, chapter, attempt or consignment rejects without progression.
- Death, cancellation, disconnect or missed observation preserves committed evidence and safely re-arms only the unresolved observation on a new eligible attempt. No double staging, no repeat payout, no real-time deadline that can permanently expire.
- Accidental or intentional attack on the neutral contact must never grant evidence or destroy the campaign; scope the contact as non-attackable where supported, otherwise clean up and retry with no story reward. Shared traffic and other pilots remain unaffected.
- Mandatory Earth visit requires commissioned outbound and return service, a verified walkable route and no unaffordable fare or standing lock. On reconnect or death preserve committed evidence and provide a recoverable path to the inspector and parked ship; no client teleport. Surface arrival alone cannot advance the mission.
- Full hold irrelevant. Verify legitimate faction standing and reachable routes do not soft-lock mandatory objectives. No global faction changes or NPC relocation.
- No client-supplied proof of observation, destination, cargo, identity, success or mission acceptance. Reconnect snapshots do not replay completion scenes.

## 10. Implementation gates and verification

Before implementation: validate Continental Gateway facility placement and surface contact identity, commission reliable round-trip transit, and implement narrow server-owned surface dialogue validation. Confirm per-pilot persisted evidence, safe movement, reconnect, death, wrong-location rejection and repeated interaction idempotency. Approve exact belt/Jovian waypoints, local contact identity and authority, proposed rewards, and the minimal observation event contract. Confirm actual runtime support for a neutral private transport, server-owned route observations, retry semantics, supported client surfaces and generalized chapter registration introduced in Chapter 2.

Tests must cover all earlier chapters unchanged; eligibility/decline; wrong order and wrong room; First Run inspection prerequisite; exact ownership of both separate private attempts; incorrect consignment, out-of-order and stale observations; no progress from mere arrival; no cross-pilot visibility or settlement; death, cancel and reconnect recovery; noncombat completion; unique receipts under concurrency; unchanged NPC baseline availability; no premature Chapter 4 or interstellar access. Manual playthrough must confirm orbital docking, shuttle descent, safe surface travel, inspector interaction, return to the same parked ship and the belt/Jovian observations are readable and materially different from prior fetch-and-fight missions. Run required Mix and JS workflows at implementation time and record actual results.

No Chapter 4 gameplay until this chapter is implemented, tested and accepted. No optional or repeatable assignments.
