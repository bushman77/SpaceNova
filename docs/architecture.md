# SpaceNova architecture

**Current source baseline: December 13, 2026.** This overview describes the migrated `main` branch and distinguishes implementation from the next content-distribution milestone. The previous detailed engineering record is preserved in [Git history](https://github.com/bushman77/SpaceNova/blob/45a84a93f530de2b6606a23468ed12ec84870618/docs/architecture.md).

## Loading a world · December 22, 2026

The [loading screen](../apps/spacenova_web/assets/js/game/zone_loading.mjs) sits beside the game root so its recovery controls remain available while gameplay is inert. The browser shows it on game entry. The desktop launcher hides it until manual or remembered sign-in begins. The native bootstrap and game bundle share the controller on the game root. Rejected credentials return the pilot to the login form.

The sector join and changes of berth start a transition. Only a drawn frame on a joined channel can finish it. On compiled Earth the current revision must have collision data, a synchronized equipment snapshot and a local player. A quick transition stays visible for at least 420 ms. Errors offer recovery immediately. After 20 seconds pilots can also reconnect while a slow load continues. The desktop client can return to the launcher. Asset delivery and server authorization are unchanged.

All 132 focused Node tests passed. The new archive test uses the installed Gateway EQG, substitutes textures for browser image decoding and supplies an empty equipment snapshot. Four additional simulations covered accepted and rejected manual and remembered sign-in. Mix was unavailable. Manual desktop, browser and paired headset verification is pending.

## Earth crew and training · December 22, 2026

[GatewayBuildings](../apps/core/lib/core/world/gateway_buildings.ex) identifies the four pairs of sliding door panels by geometry on the pinned EQG revision. The server omits those faces from its local movement index. The [client](../apps/spacenova_web/assets/js/game/gateway_buildings.mjs) opens the same panels on the decoded mesh before building collision and rendering. The installed archive and both SNC1 files stay unchanged. Restart the server and client together to avoid a mismatch. Doors stay open throughout play.

At commissioning Core traces the route from spawn through each entrance in steps of at most 15 cm. The shared roster carries the indoor floor height and 2.5 m talk radius. A blocked route disables training and omits the affected post. If the terminal route fails, the original shuttle service remains at the pad. The route check uses static geometry before placed equipment is restored.

The [Gateway introduction](../apps/spacenova/lib/spacenova/story/gateway.ex) requires the local gathering flag, the supported revision, four posts and a nonempty habitat grid. WorldChannel consumes a single contact and topic offer and asks MapServer to verify the pilot’s pose again. Under the inventory account lock, Gateway checks the equipped kit or compares a completed deposit grant ID with the latest ID saved at acceptance. The unique pilot and chapter row records completion. Normal mining settles the yield and energy exactly as before. The join response, dialogue replies and private cut update provide the current direction to the standard ground HUD.

The [playtest route](GROUNDSIDE_FIRST_CRAFT.md) leaves First Run, hull recovery, travel and quest payouts unchanged. Focused client tests passed. Server tests and a real-zone desktop and SBS playthrough are pending.

## Runtime boundaries

```text
Tauri desktop (local launcher, renderer, input, verified content)
        | authenticated JSON / Phoenix channels over HTTPS/WSS
        v
Caddy :443 --> SpaceNovaWeb / Phoenix / Bandit (private :4000)
        | authorized commands / PubSub events
        v
SpaceNova application (persistence, integration, quest domains)
        |                          |
        v                          v
Core authoritative world          PostgreSQL
        ^
        | verified collision and commissioned revision
        |
Server compiled-world candidate
```

A paired phone renders a restricted SBS visual projection through the secure headset paths, including LAN support. It is not a second authoritative pilot.

### Application ownership

- [Core](../apps/core/README.md): simulation ticks, world/session/map supervision, catalogues, navigation, movement, combat, NPC decisions and collision, plus the skill disciplines, the technology dependency graph with its validation and server-side visibility, and the capability model that decides what a pilot may own, use, repair or manufacture. Pure mechanics have no dependency on Phoenix or Ecto.
- [SpaceNova](../apps/spacenova/README.md): persistent domain ownership, account/session verification records, transaction boundaries, equipment/economy, quest definitions and progress, personal competency and acquired technology knowledge, pilot-location persistence, compiled-zone loading and event integration. Its application supervisor starts the world with persistence callbacks.
- [SpaceNovaWeb](../apps/spacenova_web/README.md): endpoint, public website, accounts, native auth API, game and helmet channels, event transport, and shared renderer code. Hosted desktop gameplay is retired.
- [Tauri client](../clients/tauri/README.md): packaged Three.js renderer, local game HTML, native credential/network bridges, input, camera prediction, SBS presentation, signed software updates, and digest-checked world reads. No embedded game server or database.

## Authority and data invariants

Identity, session validity, inventory, ownership, balances, equipment effects, progression, NPC behavior, combat damage, and accepted world positions are server-owned. Client input and prediction do not grant inventory, credits or authoritative movement. Persistent changes are validated in server domains and database transactions. Local visuals may predict between authoritative updates, but cannot create accepted state.

Compiled Earth movement is a distinct validated path protocol. The desktop uses matching solid geometry for immediate local motion; the server checks the commissioned revision, movement bounds, collision and time/distance credit. Normal acknowledgments do not rewind the camera; rejected paths reconcile to authoritative state. Territorial claims add eight storeys at 2.56 m intervals. Each movement sample resolves the nearest supporting deck or stair slope using the previous server-accepted foot height. Wall, post, console and door collisions use the swept body height. The server saves the last foot height in the surface room and recomputes support on restore. Movement packets carry horizontal samples only.

Base fixtures occupy a `fixture` socket, one per cell per storey, supported by the foundation or reinforced deck beneath them and excluded from the console cell and stair shafts. A storage fixture carries a server-minted container identity in its piece record, and its contents live in a `base` industrial inventory anchored to that identity rather than to the cell, so a rebuilt crate never inherits what the previous one held. Capacity comes from the blueprint, never from client input.

The claim's existing JSONB piece map keeps the original ground-floor keys. Upper pieces append their zero-based storey to the socket key. Restoration validates decks, spans, aligned stair flights and landings from the foundation up. Build requests include a storey checked against the server pose. Receipts, door changes, demolition confirmations and refunds address that same storey. Each rise adds two granite per reinforced deck or stair flight. Demolition is deliberately lossy: a foundation or piece returns three quarters of its build cost, floored at one block, while the claim device itself is recovered whole. No additional database migration is needed after the claim grid migration.

Native commands are restricted to bundled local pages, with bounded inputs and explicit permissions. Remote account pages do not receive native IPC privileges. Remembered native credentials use the OS credential vault. Public networking uses HTTPS; the loopback development JSON bridge has restricted routes.

## World-content lifecycle

```text
AI3D Studio authoring/export
        |
        v
Compiled EQG candidate + verified collision/manifest
        |                                     |
        v                                     v
Server commissioning                    Local renderer reads
(implemented for first Earth zone)       exact revision via native IPC

Future distribution (not implemented):
AI3D publishing --> named Git LFS source + catalog
                      |
                      v
           Launcher download and integrity checks
                      |
                      v
               Play becomes available
```

The first zone is Continental Gateway (SOL/Earth, revision 0001). See [compiled assets](../assets/README.md) for the implemented static profile and candidate commands. The currently retained HTTP archive endpoint is for older clients and deployment health checks. The new renderer has no HTTP archive fallback. Manual native import was removed.

The current published-content gate always reports waiting because no source/catalog has been configured. This deliberately blocks launcher Play and direct game activation. It must be replaced by real validated readiness after AI3D publishing/retrieval is proven. Do not equate an existing local file or a successful software update with content readiness.

### Spacecraft asset lifecycle

Spacecraft visuals follow a separate, smaller chain from compiled zones. `ai3d install-ship` enforces the runtime manifest beside a validated Studio preview, copies the GLB into the checkout, and records that asset's identity - runtime ID, SHA-256, byte length, manifest revision and whether validation was confirmed - in `.ai3d-install.json` beside it. The renderer fetches the asset as bytes, verifies them against that receipt, and parses only on a match; a registered model whose bytes do not match what AI3D recorded keeps its procedural hull and reports why. Registration in `SHIP_MODEL_ASSETS` is necessary but not sufficient, and an installed asset is a single self-contained GLB so that nothing is fetched after the check. See [spacecraft asset verification](SPACECRAFT_ASSET_VERIFICATION.md). Studio does not yet persist the runtime manifest, so validation is currently reported as unconfirmed rather than enforced.

## Networking, packaging and release boundaries

The established production deployment uses OVHcloud, Caddy public HTTPS on 443, Phoenix on private loopback port 4000 and PostgreSQL. Development uses loopback HTTP 4000 for the client and a separate trusted LAN HTTPS listener on 4443 for the headset. See [networking](spacenova-port-4000.md) and [headset certificates](helmet-local-https.md).

The root Mix version governs application/server release metadata. GitHub Actions can build Linux server and Windows desktop diagnostics on main; a signed GitHub Release requires explicit dispatch. Server deployment is separate. Future game assets are distinct from signed software releases. Keep credentials, signing keys and private certificates out of Git.

## Status and verification

The identity migration passed the reported 1,751-test local regression suite and launcher waiting-state smoke check. That does not certify live gameplay on the migrated build, full-world traversability, Windows upgrades, or production security. Preserve existing databases, legacy compatibility keys, stable native identity and historical releases. See [migration notes](RENAME_MIGRATION.md), [release runbook](spacenova-release.md), [campaign design](story/README.md), [system audit](ARCH_001_SYSTEM_AUDIT.md), [skill progression](SKILL_PROGRESSION.md), [research system](RESEARCH_SYSTEM.md), [capability model](CAPABILITY_MODEL.md), [roadmap](../ROADMAP.md) and [changelog](../CHANGELOG.md).

The [ARCH-001 system audit](ARCH_001_SYSTEM_AUDIT.md) records what each gameplay system implements today against what the skill- and technology-driven direction requires, and which of those steps need a migration or an owner decision. It was read from source, not executed, and approves no design.

The next milestone is AI3D publishing verification, followed by the launcher content downloader. Dependency advisories and installer upgrade validation remain release gates. No deployment is implied by the source migration.
