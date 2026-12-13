# SpaceNova — global quests and dynamic world events

**Status:** Owner-approved architectural direction, 2026-12-02. Global quest support and quest-triggered events (including solar flares and pirate raids) approved in principle. Specific event mechanics, frequencies, balance and production activation remain proposed. No runtime implementation or new playable content in this change.

Read [QUEST_ENGINE.md](QUEST_ENGINE.md), [MISSION_DESIGN.md](MISSION_DESIGN.md) and [CAMPAIGN.md](CAMPAIGN.md). This is an extension of the engine architecture on quest_engine, not a change to the approved SOL campaign revelations or immediate implementation order.

## 1. Independent dimensions

- Geographic scope: station, region, star system, or global (accessible universe).
- Progress ownership: pilot, party, guild, world. World means a shared server/world namespace, not implicitly every deployment.
- Activation: explicitly accepted NPC assignment, eligible event offer, schedule, authorized administrator, or committed quest outcome. An environmental hazard may affect nonparticipants without accepting a quest on their behalf.
- Lifecycle: once-only, repeatable or time-bounded. Keep these independent from scope. An instance carries a definition ID and revision, unique instance ID, scope target and owner.
- Visibility: personal, group or shared world. Do not leak private quest evidence or scope a private campaign intercept into public traffic.

The first execution engine remains personal and NPC-issued. Plan for other dimensions without requiring every scope to be implemented in the initial engine. Unsupported scopes, effects and event types must be rejected, not interpreted as personal defaults. Existing 2A mission maps remain compatible via an explicit adapter to personal, once-only campaign definitions.

## 2. Two distinct event concepts

Gameplay facts are trusted observations produced by World or a committed persistence operation (for example combat settled, cargo delivered, berth established, world event started or ended). A world event is an ongoing, server-owned simulation instance with a bounded lifecycle (for example solar flare or pirate incursion). A quest definition can subscribe to facts or request a permitted world event as a validated effect intent. It cannot fabricate facts or directly modify Core, invoke arbitrary functions or emit its own successful settlement.

Flow: authoritative gameplay fact -> indexed quest router -> pure transition -> transactional progress/reward/effect intent -> world-event coordinator -> authorized simulation command -> actual world event state -> new trusted facts. Independent eligible objectives may consume the same fact; the same fact must not count twice for a given instance and objective.

Do not dispatch on every physics tick. Index subscriptions by event kind, scope target and applicable active instance. Filter high-frequency inputs at the producer. Do not use Phoenix client broadcasts as an authoritative quest event bus.

## 3. Authoring layout (proposed)

Under apps/spacenova/priv/quests:

- sol/green_starbase/juno_rook.exs and existing NPC paths: dialogue and contact bindings.
- campaign/sol/...: personal campaign missions.
- global/player/...: geographically broad personal quests.
- global/world/...: shared contribution quests.
- global/npc/...: future shared NPC event bindings, not unrestricted callbacks.

Separate world-event definitions may live in apps/spacenova/priv/world_events/sol/ or a dedicated equivalent. Each root requires an explicit schema and loader. The current NPC loader scans .exs files outside campaign; reserve/exclude global before adding any such scripts. No unsupported files are silently accepted. Continue using literal-only maps, never evaluate scripts or permit arbitrary executable effects.

Example proposed world quest outcome (illustration only; not accepted by the current parser/schema):

    %{
      id: "global.sol.relay_restoration",
      scope: %{kind: "system", id: "sol"},
      ownership: "world",
      revision: 1,
      on_complete: [
        %{effect: "request_world_event", definition: "sol.pirate_raid",
          target: %{kind: "region", id: "<reviewed route region>"}}
      ]
    }

Example: restoration of a relay permits a scripted pirate raid in a known region; narrative causality and fairness require a specific reviewed event design. The effect is a request, never a guarantee that a prohibited, conflicting or duplicate event will run.

## 4. World-event lifecycle and triggering

Proposed states: scheduled -> warning -> active -> resolved/expired -> cooldown. Cancellation or suppression must have explicit terminal handling. Store immutable definition revision, instance identity, scope, start/end times, source and causal ancestry. Use server time, not client time. Schedule deadlines durably; recover active instances and pending commands after restart. Bounded runtime timers or periodic reconciliation can accelerate deadlines, but are not their source of truth.

Potential triggers: administrator in dev, scheduled/natural occurrence, committed global quest activation/completion, or a verified world-event outcome. A trigger is subject to a trusted coordinator's allowlist, scope rules, concurrency caps, cooldown, safety rules and causal chain budget. One logical request must create at most one instance (idempotency key includes source instance, transition and effect index). Different sources cannot bypass cooldown/concurrency restrictions. Do not retry a rejected policy decision forever. No uncontrolled event loops: validate configured trigger graphs and enforce runtime ancestry/depth and rate limits.

Persist the quest transition and durable effect request together when the transaction is authoritative; a post-commit dispatcher reconciles requests with idempotent runtime commands. Do not pretend database rollback undoes simulation side effects. Runtime facts are emitted when the world transition actually occurs, not when an intent is merely queued. Reconnect returns current warning/active state, not a replay of old events.

## 5. Initial event concepts (not gameplay specifications)

| Event | Scope | Possible quest interactions |
| --- | --- | --- |
| Solar flare | SOL system or reviewed affected regions | Warning, optional emergency telemetry and escort, temporary radiation exposure; safe routes and stations remain available |
| Pirate raid | Specific shared shipping route/region | Neutral distress/defence assignment, owned combat contributions, optional supply recovery |
| Supply shortage | Station or system | Verified deliveries with contribution receipts |
| Relay outage | Region or system | Optional repair/inspection assignment; retain essential communication and campaign recovery |
| Scientific anomaly | Region | Research and observation, no premature campaign revelations |

Natural flares should normally originate in the environment scheduler; a quest may request a reviewed scripted occurrence but should not imply pilots control the Sun unless a later approved narrative explicitly establishes that. A flare is not automatically galaxy-wide. Proposed effects such as shielding changes, ship damage, spawn counts, resource targets and rewards require separate balance and technical reviews.

## 6. Authority and fairness

Core remains database-free and owns simulation consequences. SpaceNova owns durable quest/event orchestration, participation, credits and evidence; the client presents state and sends authenticated action requests. Scripts are data only. The world-event coordinator may schedule only known event definitions and validated targets, never arbitrary commands. Normal NPC posts, baseline services, established routes, passage locks and private encounters are preserved. Use additive, temporary public event actors rather than replacing persistent NPCs. No global quest may advance another player's personal campaign, force mission acceptance, remove critical services, or make the only campaign path permanently impossible. Warning and safe retreat/alternative access precede damaging events. Avoid offline damage and griefing by event activation; no paid or repeatable farming loophole.

World quests may track community totals separately from individual contributions. Require qualifying participation for rewards; choose contribution rules, caps and join/expiry behavior explicitly per reviewed quest. Deduplicate committed cargo transfers and combat settlement IDs; protect concurrent increments and terminal settlement in a transaction. Server/world namespace, instance, objective and participant must be part of appropriate identities. Shared quest instances are not the existing 1–10 personal chapter rows. Design shared persistence only when the first real world quest is reviewed.

## 7. Rollout and verification

1. Keep personal mission transition engine and The Account Holder as the next playable milestone. Introduce scope/ownership vocabulary and event envelope design without changing legacy gameplay.
2. After personal mission integration is proven, implement the smallest global personal quest using a trusted existing fact producer; approve specific content before activation.
3. Build a shared event coordinator with durable lifecycle, idempotent command handling and scoped broadcasts. Use a harmless dev-only warning event first to validate scheduling/recovery.
4. Review one actual event (solar flare or pirate raid) and one community quest as a vertical slice. Prove both world-to-quest and quest-to-world flows before expanding.
5. Party/guild progression, repeatable contracts, permanent world changes and more event families require their own reviewed mechanics.

Future tests: scope isolation, owner isolation, duplicate facts and requests, forged client events, concurrent threshold crossing, warning/expiry/cooldown, chain loops and resource caps, restart and reconnect, event conflict/suppression, contribution eligibility, once-only rewards, no changes to existing story progress or shared NPC availability, and manual multiplayer playthrough. No test or gameplay execution is claimed for this design-only addition.
