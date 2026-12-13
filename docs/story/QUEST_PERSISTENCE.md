# Quest engine persistence — milestone 3A design

**Status:** Milestone 2B passed the owner's quest tests and umbrella regression suite. Milestone 3A code and migration are committed using the owner-generated timestamp 20261203022850. Owner reports everything passes following the local migration/test instructions; exact migration output, suite counts and precommit status were not supplied. Not deployed. Existing Story, Core and reward behavior are unchanged.

## Storage

Use a separate personal mission instance table (quest_instances) instead of overloading the 1–10 step story_progress rows. Keep the current story_progress rows and Story module authoritative for First Run and Leaked Routes. A quest instance is not yet an additional legacy chapter row.

Implemented initial table contract:

- user_id: required foreign key to player_accounts, following existing account deletion convention.
- mission_id: stable nonempty string; unique together with user_id, independent of definition revision.
- revision: positive integer, last successfully persisted compatible definition revision.
- status: active or completed; absent row means available, subject to eligibility.
- scope_kind and scope_id: persisted geographic scope (initial campaign uses system/SOL); scope is server selected, not supplied by the client.
- data: JSON-compatible map for completed objective IDs, evidence keys, funding decisions and successfully consumed event IDs; encode atoms with explicit allowlisted strings and sets as lists. Reject invalid or incompatible rows, never silently reset them.
- accepted_at and completed_at: server timestamps; completion immutable once settled.
- timestamps: UTC microsecond convention.

No persistent row or effect on offer, preview, decline or ineligible interaction. Use the database uniqueness constraint as a final defence against duplicate acceptance. This is deliberately a personal-only table; do not design world or party ownership via nullable foreign keys until their storage and contribution rules have been reviewed. Future shared event instances can use separate tables and contracts.

Reuse SpaceNova.Story.Reward and its unique user_id/reward_id constraint for mission payouts. Record reward_id equal to mission_id; credits is the actual credited amount. Details contain chapter, definition revision, gross credits, advance offset, credited amount and itemized funding paths. For M1 direct debit, receipt credits=300; for advance, credits=260. Persist the fee/funding decision with objective completion, not as a second reward receipt. No migration to existing reward rows.

## Transaction boundary and compatibility

Legacy SpaceNova.Story.record_leaked_routes locks the pilot's prologue row before checking eligibility, mutating chapter progress or updating player_accounts. Preserve that order when the new engine reads legacy prerequisites or settles credits; inspect other account writers and audit lock order before runtime wiring.

Implemented internal settlement sequence, never callable from raw client events:

1. Resolve a validated, revision-pinned mission from the registry and an Event from a trusted station adapter. No arbitrary caller-provided content or account facts at the public boundary.
2. Begin Repo.transaction. Acquire the existing prologue row lock first, then read/lock the completed prerequisite chapter, then the player account and quest instance in a consistent order. Missing account or required prior row fails closed. Do not create a prologue row just to accept a later quest.
3. Restore the active/completed instance or construct an available state if absent. Verify identity, revision and scope. For acceptance, obtain authoritative legacy chapter completion, skipped=false, all evidence flags and required reward receipts from the database. For fee confirmation, read the account's current nonnegative balance while locked.
4. Run the pure Engine.apply/4. For ignored results, perform no progress write or economic effect. For a successful result, persist the updated instance including event ID and funding decisions; settle only the supported effect intents in the same transaction.
5. Debit 40 only if the locked account has sufficient credits (guard the update against insufficient balance). Otherwise record the full Helios advance without debit. No partial debit. Reward insertion must succeed once under the existing unique receipt key, then credit the computed amount. An unexpected existing reward receipt alongside incomplete state is an inconsistency, not a reason to credit again or fabricate completion; fail closed and investigate. Any write failure rolls back progress and money together.
6. Publish HUD/dialogue/receipt only after commit. Do not emit completion or success messages from an uncommitted transaction. On reconnect, read current state/receipt without replaying effects.

A state update plus credits plus reward receipt is one database transaction. The pure engine's processed IDs alone do not protect against concurrent workers; row locks, stable instance identity and the receipt constraint are required. No per-player GenServer or extra database dependency needed.

## Integration order and test gate

1. Generate an Ecto migration using the repository's Mix task, in the spacenova app; review timestamp and account FK convention. Add schema and strict JSON-compatible state codec, round-trip tests and database constraints.
2. Implement internal settlement adapter with the existing Repo and Reward schema, no Phoenix/World wiring. Test both fee paths and boundary balances (0, 39, 40), invalid prerequisites, partial failure rollback, repeated acceptance, replay across reload, inconsistent existing receipt and no duplicate payouts. Add actual concurrency tests using separate database connections where practical; single sandbox connection does not demonstrate race safety.
3. Inspect actual station talk/acceptance/confirmation paths, bind actions to authenticated sessions and exact station/room/range, require offer/fee context, expose only eligible topics, and emit committed state. A valid Event struct is not authorization. Legacy First Run and Leaked Routes continue on existing paths. No new shared world events yet.
4. Run quest tests, full umbrella suite, mix precommit, and a manual Account Holder playthrough with both funding paths and reconnect. Validate the chapter HUD and sequence before enabling Mission 2.

Local migration generation (from repository root):

    cd apps/spacenova
    mix ecto.gen.migration create_quest_instances

The owner generated 20261203022850_create_quest_instances.exs locally; the branch now contains the populated version at that exact path. Back up the local untracked blank migration before pulling. Run mix ecto.migrate in apps/spacenova for the development database and mix test apps/spacenova/test/spacenova/quest from umbrella root for the test migration and test suite. Expected 38 quest tests (28 previously reported passing plus 10 new persistence tests). Then run mix test and mix precommit. No local migration or test execution claimed in the editing environment. FK deletion uses delete_all for owned mission instances; compare with account deletion conventions during review. The current implementation has an internal trusted-index API only, no post-commit publication, and no independent-connection concurrency test yet. The rollback test exercises an enclosing transaction. All live station authority checks, actual gameplay, lock-order audit of other writers and deployment remain pending.

Milestone 3A owner-reported verification passed. Milestone 3B1 adds a pure dialogue projection and canonical Core station_id; live mutation, independent-connection concurrency tests and the other-writer lock-order audit remain pending.

Milestone 3B2 wires the authenticated development-only station adapter. Successful dialogue effects are returned after the persistence call commits; Core proximity is a point-in-time observation, not held across database settlement. Seven adapter tests and one negative channel test added; no local execution claimed. Main story HUD, independent DB concurrency and full writer lock-order audit remain pending. See QUEST_ENGINE.md for activation and verification.

Owner manual verification: direct payment 1,700 -> 1,660 -> 1,960 credits, post-reboot balance unchanged and Juno does not reoffer M1. Presentation now reads persisted state and actual reward receipt; no storage changes. Manual advance and independent-connection concurrency checks remain pending. HUD/dialogue fixes require local retest.

## 2026-12-02 — External quest-engine review corrections (quest_engine only)

- Baseline owner verification before this review: Core 377, SpaceNova 165, SpaceNovaWeb 121, JavaScript 627; all 1,290 passed, with completed Account Holder HUD, both checks, 300-credit receipt, updated Juno greeting and footer shown in the desktop client.
- Compatible forward content revisions restore saved progress to the current revision after checking objective IDs, evidence, dependencies, fee funding, scope shape and minimum consumed-event history. Persist the new revision only on a successful mutation under the existing locks. Completed rows and payout receipts are not rewritten merely by reading them. Downgrades/incompatible saved facts fail closed with a named warning; there is no automatic reset. This is a saved-fact compatibility strategy, not archival of old definitions: unrecorded objective semantics and changed future rewards cannot be inferred from a legacy row. Review incompatible changes explicitly before deployment; do not use revision bumps to change settled evidence or fee amounts.
- Added structured feature-gated debug diagnostics for rejected transitions, routing, dialogue and prerequisite failures, and warnings for decode failures, missing receipts and rolled-back settlement. Disabled invalid catalog content logs an error without aborting application startup. Enabled invalid content still fails startup.
- Moved mission HUD prompts, chapter title and contact labels into validated presentation data; readiness derives from the actual objective set. Eligibility consumes the legacy Story.public completion fact instead of a numeric terminal step; Persistence owns eligibility/receipt DB reads and retains the prologue-first lock order and receipt invariant.
- Catalog discovers every campaign/**/*.exs, validates roster and Router, rejects duplicate mission IDs/revisions and ambiguous cross-mission topic IDs, and publishes the immutable snapshot through persistent_term (owned by the supervised process). Channel routes known topics, not a hardcoded chapter prefix; existing following_money topics remain compatible, new content uses quest.*. No arbitrary client event or content execution. HUD chooses active, then available, then completed, with stable mission ID as a deterministic tie-break; explicit dependencies between scripted missions remain future work. Station returns the selected HUD projection from its already-loaded/committed state, avoiding a redundant load of that mission in the channel. Other eligible missions still require reads; this is not a bulk query optimization or a dynamic reload implementation.
- Named unknown literal keys and non-existent parser atoms without atom creation; simplified expiry diagnostics without altering authorization. An abandoned/unfinished mission with an advance incurs no debit until turn-in. There is no abandonment/reset API today and mission identity is once-only, so it cannot be farmed by resetting; design explicit settlement/forfeiture before adding abandonment.
- Nine additional quest tests authored (61 expected, formerly 52), covering revisions, processed history, content validation, generic presentation, completion facts, catalog discovery/disabled isolation and literal keys; existing station tests extended. No new database migrations, production activation or second mission. Editing environment attempt to run mix test failed with exit 127: mix: command not found. No compilation, regression, precommit or new gameplay pass claimed. Run mix test apps/spacenova/test/spacenova/quest, mix test, mix precommit and verify the existing completed pilot in dev. Independent DB concurrency and account writer lock audit still outstanding.


## Scripted mission sequencing (Following the Money)

Same-chapter successor prerequisite uses `%{mission_id: previous_id, chapter: chapter, flags: [authored_evidence], receipts: [previous_id]}`. Catalog/Router validate existence, exact chapter, authored evidence and acyclic dependencies. Read-only eligibility decodes the same pilot's predecessor and requires completed state plus receipt; settlement repeats this after prologue/account serialization, locking predecessor instance. Legacy chapter prerequisites unchanged. No migration or new quest instance on read. HUD prefers active, eligible offer, then completed at greatest dependency depth. Current authored M1 is unchanged. Synthetic tests added; Mix formatting, compile, regression, independent-connection concurrency and real second-mission playthrough pending. Next: authenticated Venus remote-contact support and terminal Mercury settlement. Production stays disabled.
