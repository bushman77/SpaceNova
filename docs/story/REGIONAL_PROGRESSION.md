# Regional research and the Fractured Passage

**Direction approved 2026-12-16.** The first 24 regional technology definitions and server-side trial location checks are implemented in `Core.Technology.RegionalCatalog` and `Core.Technology.Site`. Mission beats, evidence-producing interactions, recipe outputs, facilities, expansion surfaces and live passage authorization remain implementation work. Existing First Run, chapter IDs, receipts, inventories and ships are preserved.

## Design law

Discovery is regional; acquired knowledge is portable; manufacturing depends on actual materials, infrastructure, skills and access. Research trials are local and require a commissioned powered facility, typed evidence, prerequisites and ordered analysis, prototype and validation results. Travel alone never grants knowledge. A traded item can be used by a qualified operator without its manufacturing entitlement. Basic hand crafting remains free of research gates. There is no character XP level, compulsory specialization or offline mining. A new planet should introduce new problems and viable alternatives, not replace everything built earlier.

The catalogue uses the existing system IDs and phase order. Its public foundation nodes teach familiar engineering; hidden discoveries become visible only when relevant evidence is held. It is not a list of commissioned world assets. Current canonical surface coordinates are SOL-only, so non-SOL trials fail closed until expansion geography is commissioned. No passage, existing passenger service or lawful equipment use is changed by this increment.

## Groundside — the practical lesson

At Continental Gateway the player starts without tools. Gather by hand, assemble the Basic Power Pack and Basic Cutter, learn how power and wear constrain extraction, then make basic protection. Recover the grounded SunRacer's specification plate, study foundation engineering, structural alloys and storage, validate the drive restoration process, fabricate and fit the component, obtain yard signoff and fly to orbit. Personal starter recipes do not require a laboratory; drive restoration does. Public starter research facilities and repeatable access to essential materials must exist before activation. No veteran is forced back to Earth to repeat onboarding.

Suggested yard dialogue: "A working part and the ability to make one are two different things. We'll teach you the second. Out there, the same problem has a different answer on every world."

## SOL — The first interconnected economy

The core plot remains the leaked route, the rescue, the freight investigation and the outer-system calibration record. Regional engineering introduces the physical meaning of the evidence without prematurely naming the culprit.

| Location | Research specialization | Narrative use |
| --- | --- | --- |
| Earth | Foundation engineering, structural alloys, energy storage, precision electronics, life support and drive restoration | Groundside repair; independent industrial records at Continental Gateway |
| Mars | Dust seals and closed-loop habitats | First Run medical cargo gives context; later optional engineering contracts establish life-support and seal expertise |
| Venus | Corrosion barriers and active thermal control | Nadia's existing case remains intact; later independently acquired corrosion and thermal trial data explain special freight handling |
| Mercury | Thermal alloys and solar conversion | Orin's existing evidence remains intact; later workshop contracts explain why high-output power hardware matters |
| SOL | Passage calibration and transit | Beyond the Frontier recovers authenticated calibration; The Gateway validates the approach, teaches passage operation and prepares the crossing |

For Chapter 03, keep the existing consignment discrepancy and military-grade classification. Add a technical annex to the *later* investigation: temperature, corrosion, power and endurance requirements link independently certified regional research to the shipment. These are engineering clues, not proof of the supplier or the conspiracy. Do not rewrite already completed quests or silently make their existing evidence award technology.

Chapter 04 introduces a recovered calibration record that opens the SOL passage research branch. Chapter 05 uses a verified approach trial and the acquired `passage_transit` knowledge in addition to existing campaign clearance and physical ship/route checks. Research cannot manufacture a wormhole, grant a ship, or substitute for safe equipment. Production clearance remains locked pending implementation and playtest. Provide contracts or lawful commissioned work for necessary evidence and avoid one-off lost-item softlocks.

## Expansion — first act

| Phase / existing campaign | Regional research | Narrative integration |
| --- | --- | --- |
| 02 Alpha Centauri / Beyond the Frontier | Adaptive biochemistry; stabilizer diagnostics | A damaged ship and unfamiliar operating conditions create repair and local survey jobs. Compare verified stabilizer telemetry with SOL calibration; the missing convoy lead remains. |
| 03 Barnard's Star / The Missing Convoy | Cryogenic materials; convoy reconstruction | Recover survivors and blackbox evidence; identify cold-induced failures versus deliberately falsified records. Repair methods remain useful elsewhere. |
| 04 Sirius / Merchants of War | High-density storage; power regulation | Inspect declared power equipment and validate regulator behavior. The trading exchange and shell contracts become a real supply-chain investigation, not a higher-tier shop. |
| 05 Epsilon Eridani / The Black Ledger | Remote industrial control; beacon forensics | Authenticate controller logs, independently compare beacon traces and connect experimental operations to payments. |
| 06 Tau Ceti / The Directorate | Field-resistant composites; resonance countermeasure | A cross-system prototype combines Barnard materials knowledge, Sirius power and Epsilon Eridani forensics. It provides a practical response to instability after the existing organizational reveal. |

All named technologies are fictional game systems, not claims of real-world planetary materials or life. Specific non-SOL bodies, resources, NPCs and manufacturing outputs are intentionally uncommissioned. Phases 07–29 retain the existing campaign outline; design their branches when those regions are authored rather than forcing speculative content into the runtime.

## Evidence and mission authority

The exact evidence keys and dependency expressions are in the regional catalogue. Each key needs an owning server event, source location, proof provenance, eligibility check and replay/recovery rule before exposure. A dialogue click, client coordinate, quest reward or purchased product is not sufficient to prove a prototype succeeded. Campaign evidence and technical evidence are separate unless an authored server event explicitly connects them. Server-owned trial anchors determine where experimental work is valid; player-provided location options cannot authorize it. Do not transmit raw hidden catalogue data.

Research knowledge travels; manufacturing checks remain the responsibility of authoritative recipe and capability settlement. Future access gates must preserve existing pilots and return travel, require appropriate actual installed equipment and not confuse acquired knowledge with physical flight clearance.

## Implementation sequence

1. Stack-safe inventory and personal recipes; first power/extraction loop.
2. Groundside research bench and evidence producers; commission Earth research, craft the drive component and validate signoff.
3. Planetary facilities, regional surveys and prototypes; author SOL engineering contracts and later supply-line annex.
4. SOL passage calibration and authoritative clearance, with failure/retry and veteran compatibility tests.
5. Commission Alpha Centauri geography, facilities, story chapters and portable knowledge/equipment logistics. Repeat for later systems.

No UI, evidence producer, facility commissioning, manufacturing recipe, quest activation or travel unlock is claimed by the catalogue commit.
