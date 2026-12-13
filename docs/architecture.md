# Architecture through Milestone E.2.2

## Public networking

Production targets `https://spacenova.info` via Caddy HTTPS on 443 and private Phoenix HTTP on 127.0.0.1:4000. `PHX_HOST` remains configurable; WebSocket origin checks use the configured endpoint host. Native Tauri origins and local development remain separate. DNS and TLS must be verified before the production hostname and client release are switched; see [release procedure](spacenova-release.md).

## Umbrella boundaries

- `apps/core` owns configurable game-data catalogs, pure stat, movement,
  combat, and NPC decision mechanics, player sessions, and the supervised OTP
  world runtime. It has no Phoenix, Ecto, or PostgreSQL dependency.
- `apps/spacenova` owns PostgreSQL persistence and the account, fleet,
  inventory, loadout, preference, and title domains. It adapts persisted
  loadouts into pure core stats and delivers core events through Phoenix
  PubSub.
- `apps/spacenova_web` owns browser-session authentication, the authenticated
  game socket and world channel, HTTP routes, and the Canvas 2D client. It
  translates browser intentions and Core events without owning simulation
  mechanics.

`SpaceNova.Application` starts the repository, DNS discovery, Phoenix PubSub,
and then `Core.World.Supervisor`. The world supervisor owns its Registry,
session manager, and configured map processes as one ephemeral consistency
boundary. `SpaceNovaWeb.Application` separately supervises web telemetry and
the endpoint.

## Persistent player-state invariants

1. `SpaceNova.Accounts.register_account/1` accepts only username, email, pilot
   name, and password. Currency, progression, faction, verification, session,
   and active-ship values are server controlled.
2. Registration inserts the account, one starter ship, both loadout
   configurations, inventory, settings, and titles in one `Ecto.Multi`. Any
   provisioning failure rolls back the account and all related rows.
3. Fleet ownership is represented only by `player_ships`; the former duplicate
   ownership list in inventory is not used. Adding an already-owned ship is
   idempotent, restricted to catalog definitions, and always ensures
   configurations 1 and 2 exist.
4. Inventory stack mutations lock the account's `player_equipment` row with
   `FOR UPDATE`. Counts cannot become negative and unknown equipment ids are
   rejected.
5. Loadout mutations require the acting account id. The owned loadout and
   inventory are locked, slot bounds and ship capacity are checked, and item
   removal/replacement/return happen in one transaction.
6. Player and ship foreign keys cascade on account deletion. Unique indexes
   enforce one inventory/settings/title row per account, one ship definition
   per account, and one of each loadout configuration per owned ship.
7. Database checks enforce valid faction ids, non-negative persistent
   balances/experience, positive levels, ship and rank ids, and configuration
   numbers 1 or 2.

## Ship statistics invariants

1. Ship, laser, speed-generator, and shield definitions are configurable game
   data. The initial values are placeholders until balancing is verified.
2. Hit points, shields, absorption, regeneration, speed, damage, and cargo are
   derived by pure functions. Computed values are never persisted.
3. Equipment ids and slot compatibility come from the catalog; a laser cannot
   occupy a generator slot, and only the catalog-defined ship capacity is
   usable.
4. Configurations 1 and 2 are calculated independently from their actual
   equipped loadout state.
5. The Phoenix has a catalog-defined built-in pulse emitter. It gives existing
   and new pilots non-zero base damage without granting or duplicating a
   persistent inventory item during world connection.

## Pure combat and NPC invariants

1. `Core.Combat` validates entity kinds, alive state, range, simulation-tick
   cooldowns, and server-owned damage. Negative damage is normalized to zero.
2. Shield absorption is clamped to the valid range. Applied shield and hull
   damage cannot exceed the target's remaining values, and neither resource
   can fall below zero.
3. Only player-to-NPC and NPC-to-player targets are valid. PvP, NPC friendly
   fire, and client-supplied combat statistics are rejected by construction.
4. `Core.NPC.Catalog` contains configurable definitions and spawn/respawn data.
   The initial original enemy is the `Rift Skirmisher`; its values are
   provisional.
5. `Core.NPC.AI` is pure and bounded. Its `idle`, `patrol`, `pursue`, `attack`,
   and `destroyed` transitions use deterministic patrol points and tick-based
   attack readiness, with no pathfinding or wall-clock dependency.
6. `Core.Combat.ActionCatalog` defines the ten-slot action surface as data.
   Assigned actions expose a stable ID, action type, and activation mode. Slot
   1 is the toggle-mode X1 ammunition action and the remaining slots are
   empty; activating an empty slot has no inventory or ammunition side effect.
   X1 references, but is not, the server-defined Phoenix pulse-emitter weapon.
   The emitter continues to own its 700 ms cooldown, while player damage still
   comes from the connected ship's server-derived combat statistics.

## Authoritative world invariants

1. The initial `1-1` map owns all connected player and NPC positions, health,
   targets, cooldowns, AI state, destruction, and respawn queues in one
   GenServer. Clients submit intentions, never positions or combat results.
2. Movement destinations must be finite coordinates within the configured map
   boundaries. Each tick advances linearly by the connected ship's derived
   speed without overshooting.
3. A player has at most one live in-memory session. Every movement, targeting,
   engagement, action, and attack command resolves the session-bound entity.
   Disconnect removes the player and immediately clears NPC pursuit of that
   entity.
4. Tick duration, automatic ticking, map definitions, and the event sink are
   runtime configuration. Tests disable timers and drive ticks synchronously.
5. NPC IDs use the reserved `npc:<map>:<type>:<spawn-slot>` namespace. Joins
   reject an entity ID already used by either a player or NPC.
6. NPC spawns are deterministic. Destruction removes an NPC from snapshots and
   records a tick deadline; respawn recreates the catalog-defined entity at its
   original spawn without a database query.
7. The map GenServer serializes simultaneous attacks, so a successful attack
   updates the cooldown before another command can run. Destroyed targets are
   removed or marked dead before subsequent commands are evaluated.
8. Player `target_id` is selection only; `engaged_target_id` is the explicit
   combat lifecycle. The map process owns one atomic laser toggle used by both
   the direct control command and X1 action activation. Starting validates the
   selected live NPC and weapon; stopping clears only `engaged_target_id`, so
   the selected target remains available for a later resume. The legacy
   explicit engage and clear/disengage operations remain available, with the
   latter continuing to clear both states for Escape and explicit cancellation.
   Engaging never creates a timer or process. Each bounded map tick attempts at
   most one eligible attack per engaged player, preserves engagement through
   cooldown or temporary range failure, and clears it when either participant
   or the target identity becomes invalid.
9. Combat does not replace movement state. Players retain destinations and
   continue moving at normal server-owned speed while engaged; firing never
   teleports or steers a ship into range.
10. NPC destruction clears every matching selection and engagement before the
    deterministic spawn slot can respawn. The recreated NPC cannot inherit the
    previous lock even though its catalog spawn-slot ID is stable.
11. Core emits transport-neutral movement, NPC-state, targeting, engagement,
    laser, damage, destruction, respawn, and world-state events.
    `SpaceNova.World.PubSub` publishes them on `world:<map-id>` topics.

## SOL tactical merchant invariants

1. A tactical Scow is a temporary map actor leased to one authenticated pilot
   but retains the strategic vessel ID, voyage identity, faction attribution,
   cargo settlement boundary, origin, destination, and projected course.
2. Neutral selection and attack intent do not provoke a merchant. Only a
   server-confirmed weapon impact marks that exact tactical lease as provoked;
   its target list then contains only the owning pilot.
3. Scows remain in `:cruise` or `:evade` while defending. Their turret may
   generate one cooldown-eligible action without replacing the existing route
   destination or switching to Dart pursuit behavior.
4. NPC AI evaluates range against the post-player-movement tick snapshot.
   MapServer carries that authoritative firing position into resolution, then
   rechecks current alive state, target validity, cooldown and range against
   that same origin before applying damage and publishing `:laser_fired`.
   NPC route movement later in the tick therefore cannot invalidate a shot
   that was legal when selected.
5. Scow encounter placement first tries front, side and rear positions 340
   units from the pilot. Every candidate passes normal map-boundary and
   planetary-exclusion checks; the prior 520-unit positions remain fallbacks
   when all preferred positions are unsafe. No ship is teleported after the
   encounter starts.
6. At 80% remaining hull or below a Scow retains its destination and enters
   faster evasion. At 35% or below it surrenders, clears its target and
   destination, and stops. Surrendered or destroyed actors cannot generate or
   resolve attacks.
7. The current private tactical-lease model authorizes each pilot and weapon
   against only that lease's NPC. It prevents another encounter's Scow from
   targeting or damaging the wrong pilot; genuinely shared tactical combat is
   a separate future architecture.

## Browser transport invariants

1. Credential login rotates the persisted account session. The game page
   issues a short-lived signed token containing that session identity; socket
   connect verifies both its signature and the still-current database session.
2. Only authenticated sockets can join `world:1-1`. A channel creates exactly
   one Core session, binds movement and combat to that session, and disconnects
   it when the channel terminates.
3. Movement payloads contain destination coordinates; targeting contains only
   an NPC ID; engagement, laser toggle, and disengagement contain no combat
   values; action activation contains a bounded slot number. Client-provided
   entity, session, target, damage, range, position, and cooldown values are
   ignored by these commands.
4. Channel join returns a full authoritative snapshot and persisted HUD data.
   Core PubSub events are forwarded to all joined clients; multiple clients
   therefore render the same tick-owned player positions.
5. The Canvas renderer interpolates displayed positions toward the latest
   server snapshots. Mouse input never changes an entity position locally, and
   visual damage updates consume authoritative laser/world events.
6. Primary pointer-down first restores gameplay focus and then hit-tests live
   NPCs with the same world-to-screen transform and catalog dimensions used by
   rendering. An NPC hit submits only target selection; empty-space clicks
   enter the existing pointer-capture navigation path, including click-and-hold
   retargeting. Buttons, drag handles, and editable fields retain their native
   keyboard behavior and are excluded from combat shortcuts.
7. The renderer reads replicated `engaged_target_id` for every player. Combat
   facing is recalculated from interpolated player/target positions each frame
   and smoothed across angle wrap; navigation facing remains independently
   tracked and becomes authoritative visually as soon as engagement clears.
8. The hotbar is rendered from structured server definitions. Number-row keys
   and clicks submit the same slot activation without client-side slot behavior
   branches. `ControlLeft` and `ControlRight` submit the same authoritative
   laser toggle as X1; repeat keydowns and unintended Ctrl chords are ignored.
   Space is reserved for a future single-shot rocket and reports that the action
   is unavailable without submitting an attack. Esc explicitly disengages and
   clears selection. `AUTOFIRE`, `STANDBY`, toggle-action active styling, and
   cooldown shading derive from authoritative engagement and simulation-tick
   state rather than optimistic client flips.
9. Right-click selection and the target-nearest button remain available as
   alternatives to left-click selection.
10. The minimap uses the same pointer-navigation lifecycle as the main canvas,
    but projects pointer coordinates through its letterboxed authoritative map
    bounds. It submits destination intentions only while the HUD is locked, the
    panel is visible and expanded, and the world channel is joined. Hold input,
    cancellation, and pointer-capture cleanup do not mutate combat state.
11. All included graphics are original placeholders. A versioned client catalog
    separates ships, NPCs, lasers, explosions, drones, and backgrounds so later
    art changes do not alter networking or simulation code.

## Cockpit presentation invariants

1. `CockpitWindowManager` is a presentation-only boundary. It owns window
   position, visibility, collapsed state, minimap width, focus order, editing
   lock state, and local persistence; it does not submit or mutate movement,
   targeting, combat, health, cooldown, or entity state.
2. Each managed panel has a stable `data-cockpit-window` identifier and one
   dedicated header handle. Pointer dragging is available only when the HUD is
   unlocked, uses pointer capture, and is cancelled on pointer cancellation,
   capture loss, window blur, hidden documents, lock, or teardown.
3. Cockpit pointer events stop at the panel boundary. Normal panel buttons stay
   interactive while locked. The main space canvas and the minimap canvas are
   separate pointer-navigation surfaces and share no local movement state.
4. Layout payload version 1 stores only finite window coordinates, minimap
   width, visibility, collapsed state, and HUD lock state under
   `spacenova:cockpit-layout:v1:player:<numeric-player-id>`. Authentication
   tokens and world state are never persisted. Parse, schema, quota, and
   storage-access failures fall back without interrupting gameplay. Payloads
   created before minimap sizing retain their existing fields and receive the
   current default width.
5. Desktop coordinates are clamped against header and hotbar safe areas on
   restore, drag, keyboard movement, collapse, visibility changes, and resize.
   Floating minimap width changes in 40-pixel steps, is bounded from 192 to 520
   pixels, and is additionally clamped to the available viewport. Below 720
   CSS pixels or 620 CSS pixels in height, windows enter a horizontally
   scrollable dock, dock sizing overrides floating width, and drag input is
   disabled.
6. Ship status and target information consume the same authoritative entities
   already used by the renderer. Collapsing or hiding presentation cannot alter
   selection, engagement, attacks, movement, cooldowns, or server state.
7. `MinimapRenderer` owns the sole minimap canvas and its resize-observer
   lifecycle. It projects interpolated entity positions into authoritative map
   boundaries at a throttled 20-frame-per-second ceiling. A separate
   `PointerNavigation` instance converts valid canvas gestures back through the
   same projection and submits destination intentions through the joined world
   channel; the server remains authoritative for validation and movement.
8. The action hotbar remains outside the managed window stage and anchored at
   bottom center. The window-manager keyboard handler consumes only arrow keys
   on focused drag handles while unlocked, leaving combat and hotbar shortcuts
   to the existing guarded control path.
9. Minimap decrease and increase controls remain available while the HUD is
   locked and cannot begin a header drag. The resize observer updates canvas
   backing dimensions after a floating-width change, so navigation projection
   continues to use the rendered CSS dimensions.

## Build and release artifact boundaries

1. `apps/spacenova_web/assets/` is the Phoenix browser source package. Its
   `package.json` and `package-lock.json`, CSS, JavaScript, tests, and vendored
   source modules are tracked; `node_modules/` and accidental root-level
   command-token files are ignored.
2. Undigested files in `apps/spacenova_web/priv/static/` are deployable source
   inputs. Original game SVG artwork, the favicon, and `robots.txt` stay under
   source control. `mix assets.build` writes compiled CSS/JavaScript under the
   ignored `priv/static/assets/` directory.
3. `mix assets.deploy` runs the minified Tailwind and esbuild pipelines and
   then `phx.digest`. The resulting cache manifest, gzip copies, and 32-hex
   fingerprinted copies are reproducible release output and are ignored rather
   than tracked. Release construction must run the deploy task before booting
   the production endpoint that consumes `cache_manifest.json`.
4. The umbrella root is not an npm package and therefore owns no npm lockfile.
   Dependency locks remain scoped to their consumers: `mix.lock` for the
   umbrella, the Phoenix asset `package-lock.json`, the Tauri
   `package-lock.json`, and Tauri's `src-tauri/Cargo.lock`.
5. `clients/tauri/` tracks launcher UI/Rust source and its package locks.
   Node dependencies, generated bindings, Rust targets, and local package
   output remain under ignored `node_modules/`, `src-tauri/gen/`,
   `src-tauri/target/`, and `dist/` boundaries. The Linux, Windows, and signed
   release workflows package from those generated locations and upload them as
   workflow/release artifacts, not repository source.
6. Signed desktop publishing remains an explicitly dispatched `sbs`-branch
   operation guarded by signing secrets and version matching. Local validation
   may build unsigned installers, but it cannot substitute for the uninvoked
   signed multi-platform release workflow.

## Test baseline

The test suite covers complete registration provisioning, rejection of
client-controlled authoritative values, authentication and company selection,
idempotent ship provisioning, ownership-scoped active ships, inventory bounds,
slot validation, atomic equipment replacement, and cross-account loadout
authorization. Multi-connection regression tests issue simultaneous inventory
withdrawals and simultaneous equips to prove that one item cannot be consumed
or equipped twice. Pure tests cover catalogs, stat aggregation, equipment
constraints, boundaries, movement, combat calculations, NPC definitions, and
AI transitions. Headless tests cover deterministic NPC spawning/movement,
range and cooldown enforcement, damage/destruction/respawn, repeated and
concurrent attacks, persistent engagement, automatic cooldown cadence,
out-of-range pause/resume, movement during combat, destruction/respawn lock
clearing, dead-player rejection, action validation, cancellation, and
disconnect cleanup. SOL merchant regressions additionally cover neutral
non-aggression, confirmed-hit provocation, decision-time range preservation,
Garnet damage/events, exact cooldown readiness, out-of-range rejection,
course and evasive movement, surrender/destruction, settlement preservation,
and per-pilot tactical isolation. Laser-control regressions additionally cover direct and
X1 alternating toggles, selection-preserving stop/resume, clear semantics,
cooldown preservation across toggles, sequential NPC engagements, invalid or
empty actions, missing targets, unauthorized sessions, and destroyed players.
Channel integration tests additionally cover signed socket authentication, map
authorization, spoofed combat values, structured hotbar commands, multiplayer
engagement replication, combat broadcasts, and simultaneous players.
JavaScript tests cover pointer-navigation preservation, left-click selection
without movement, render-dimension hit testing, all ten number keys, both Ctrl
keys, held-key and modifier guards, reserved Space behavior, metadata-driven
active state, combat-facing precedence, moving-target rotation,
navigation-facing restoration, and authoritative health updates. Cockpit tests
additionally cover drag lock state, collapse,
visibility, reset, versioned persistence, corrupt storage fallback, clamping,
responsive docking, pointer cleanup, canvas isolation, keyboard access,
reduced motion, and minimap projection, throttling, and lifecycle cleanup.
Minimap-size regressions additionally cover locked controls, 40-pixel steps,
persistence and reload, legacy payload preservation, reset, configured and
viewport bounds, responsive docking, and the existing continuous steering and
combat-isolation paths. The authenticated game-page test asserts three stable
cockpit windows, exactly one minimap canvas, and both sizing controls.

## Known baseline limitations

- Milestone E.1 navigation, NPC targeting, persistent laser engagement, combat
  facing, and circular combat maneuvering were manually verified. Broader
  two-player observation remains deferred.
- The E.2.1/E.2.2 cockpit, minimap navigation, and minimap sizing have not been
  manually verified in a browser at the target desktop and mobile viewport
  sizes.
- The revised Ctrl/X1 toggle, Space reservation, focus restoration, and
  stop/resume flow have not been manually verified in a browser.
- Destroyed player respawning, configurable or consumable ammunition beyond
  the non-inventory X1 identity, rockets, loot, rewards, PvP, portals, spatial
  partitioning, persistence/recovery for live map state, and multi-node world
  ownership are not implemented.
- Catalog values and the starting map are provisional placeholder game data.
- The existing dependency lock must be reviewed regularly with `mix hex.audit`.
  Dependency advisories are release blockers for an internet-facing server.

## Next vertical slice

Manual browser acceptance should verify layout persistence, minimap sizing,
responsive dock transitions, continuous minimap steering, Ctrl/X1 alternating
toggle behavior, target-preserving stop/resume, Space messaging, and canvas
focus restoration while retaining map-process authority. Multiplayer
expansion, broader two-browser validation, player recovery, and server-owned
rewards or consumable ammunition remain deferred.

## Unified release packaging (2026-11-06)

The umbrella root `mix.exs` is the sole public release-version source. The Linux release manager at `scripts/spacenova` triggers an exact-`sbs`-commit GitHub Actions pipeline; platform-specific Tauri/Cargo/npm version fields are generated in ephemeral CI workspaces. All GitHub release filenames are stable and version-free, while tags and internal OS package metadata remain properly versioned.

Release CI gates full Elixir, browser JavaScript and Tauri tests, builds the Ubuntu 24.04 x86_64 `space_mmo` OTP release after asset digestion, exercises a temporary database migration and HTTPS startup, and packages Linux/Windows Tauri installers. The publish job validates installer signatures, creates `SHA256SUMS` and `latest.json`, and publishes all assets together via a draft release. Signing credentials remain in GitHub Actions secrets. EC2 deployment is deliberately independent of release publication; Android SBS remains a server-served viewer. See `docs/spacenova-release.md`.

Validation status: helper commands were reviewed; full CI signing, release publication and real-device verification are pending.

### Local server diagnostic isolation (2026-11-06)

The `scripts/spacenova server` diagnostic builds `git archive HEAD` in a temporary isolated workspace. It fetches production dependencies and digests assets there, avoiding the live checkout and ignored local development TLS keys. Official server artifacts remain CI-built on Ubuntu 24.04, with production secrets injected only at deployment.

### Production network topology reconciliation (2026-11-06)

EC2's current public endpoint is Caddy TLS on 443 forwarding to the private Phoenix HTTP socket at 127.0.0.1:4000. `SPACENOVA_PROXY_MODE=true` selects this mode at runtime while preserving direct TLS on port 4000 as an explicitly configured alternative. Phoenix's production SSL plug rewrites Caddy's trusted forwarded scheme to prevent proxy redirect loops and retain HSTS. The launcher defaults to the correct public origin without `:4000`, while preserving local development on loopback port 4000. See `docs/spacenova-port-4000.md`.

### Public SpaceNova title screen

`PageController.home/2` renders a public HEEx title screen with scoped CSS in `assets/css/spacenova-home.css`. It uses existing browser authentication routes and does not alter the authoritative game or native transport. The approved static WebP belongs at `priv/static/images/landing/spacenova-space.webp`; the existing SVG is a fallback until the artwork is installed. Asset deployment and browser checks are pending.

The public title screen now uses `SpaceNovaWeb.TitleSettings.menu/1`, an auto-dismiss native HTML popover with intrinsic width and translucent styling. Its browser network diagnostics use a same-origin HTTP GET only on demand, with a five-second timeout. They do not measure gameplay transport or change system proxy settings. The native Tauri launcher remains responsible for its own persisted proxy configuration. Manual browser checks and the full local test/build gate are pending.

The installed Tauri launcher now exposes its original native proxy controls through a top-left settings disclosure. It reads and saves the same local network.json via existing validated commands and restarts to apply the proxy. No remote Phoenix page receives native networking capability. The menu is accessible even when the selected game server cannot be reached. Native rebuild and manual verification remain pending.

The native launcher shares the Phoenix title screen stylesheet and approved artwork at build time via `stage-client.mjs`. The local launcher HTML preserves the native game launch path and account actions, while server selection, proxy preferences and client tools reside in its top-left menu. The installed app does not load the remote homepage to display its title screen. Native package identity and IPC security remain unchanged.

The generated native game document uses the staged SpaceNova title stylesheet for its initial authentication overlay. Native-only card rules reside in native_shell.css; the overlay is hidden after authentication, so game UI and transport remain unchanged. The window title is SpaceNova, but package name, updater identity and IPC capabilities are unchanged.

### SpaceNova Atlas command layout

The shared HEEx Atlas now organizes native and browser controls into the top bar, a left command toolbar and an existing movable right instrument stack. The settings disclosure hosts the existing mouse controls and headset/reset/sign-out actions; diagnostics toggles the existing bandwidth panel. Connection, pilot and mission readouts reflect existing client/server state rather than inventing data. `native-game-markup.mjs` converts the additional icons and retains the same logout and gameplay IDs. Cockpit/SBS and authoritative navigation are unchanged. Full tests and visual verification pending.

### SpaceNova strategic orrery

The optional local Three.js `SolarOrrery` is injected into NavigationComputer by the shared SpaceClient, alongside the original SVG overhead renderer. Both use the existing reversible SOL chart projection; ray-plane picks are converted back through solarChartToPosition before the unchanged navigation validation and server callbacks. The orrery renders on camera, selection, resize, or navigation updates, not its own frame loop. It does not alter server state or transmit visual assets. Native client builds bundle the same module via the existing asset pipeline. Planet textures are schematic procedural markings, not ephemerides. The fallback is the overhead chart. Full build, GPU and input verification pending.

Native orrery frame presentation uses a retained WebGL buffer copied to a regular canvas. The overhead renderer stays visible until a usable initial frame is confirmed; render failure restores overhead and exposes an on-screen reason. This avoids a blank but interactive navigation surface. Native GPU verification pending.

Orrery wheel zoom scales the camera and orbit target about a world-space point on the cursor ray, preserving its perspective projection. Object surfaces and label depth take precedence over the orbital plane; near-horizon empty space uses a camera-facing target plane. This is presentation-only, with unchanged chart picking and server authority.

Green Starbase approach no longer displays a redundant manual docking popup. The server-verified stationary hold drives the existing five-second countdown and docked transition; collision warnings and launch controls remain available. The legacy server docking endpoint is unchanged.

The cockpit ship_status window is a compact hull/shield/actual velocity readout. The full readout acts as the unlocked drag handle, and the existing visibility menu remains authoritative for local HUD layout. Previously saved collapsed states are normalized without resetting placement or minimap preferences.

The Orrery caches miniature models by contact ID/class/colour, reusing shared player, Scow and Dart geometry. Map course bearings and bounded visual scaling affect presentation only. The free waypoint is a yellow navigation peg; existing route coordinates and click/hail callbacks remain unchanged.

### Global pilot communications

The pilot socket joins chat:global independently of world:* and subscribes across region handoffs. GlobalChatChannel derives sender identity from verified socket assigns and uses a supervised, node-local ChatLimiter. Messages broadcast only to connected subscribers; no persistence or gameplay authority. The shared desktop HUD retains a bounded text-only log; chat keyboard capture precedes flight handlers and existing release methods clear held input. The phone and SBS view are excluded. Two-client acceptance and moderation features remain outstanding.

### Unified pilot communications

Global and direct chat use separate Phoenix channel subscriptions on the same socket. The direct channel derives its internal PubSub inbox from authenticated pilot ID; only the sender and recipient inbox receive a tell. Shared ChatMessage validation and ChatLimiter cover both channels. Ignore preferences use account data under row lock, no schema migration; direct checks both accounts and global display filters the stable ID locally. Live-only accepted sends are not delivery receipts. Party/guild membership and moderation remain future milestones.

Communications availability is checked before desktop VR synchronization and interpolation, preserving the original rendering-loop adjacency contract.

The Orrery left-button gesture pans the camera target parallel to the orbital plane, scaled by perspective distance and elevation. A five-pixel threshold preserves ordinary selection, and pointer capture suppresses clicks after a drag. Middle-button orbit and cursor-centred wheel zoom are unchanged; panning does not affect simulation or network state.

Player laser reach is currently 1,080 world units, resolved by Core.Combat and replicated in the player snapshot. The local instant preview uses that value, with a matching fallback. The server still resolves each wing ray and validates locked shots; NPC range and cooldowns are unchanged.

### Temporary pilot parties

Phoenix Presence provides a public pilot-name directory on chat:party; all private party state and messages are sent directly to monitored authenticated channel processes by PartyManager. Membership is serialized, six seats maximum, invitation expiry 60 seconds, reconnect grace five minutes. Leader departure transfers leadership; server restart clears state. The current implementation is single-node, with no database tables, guilds or shared navigation markers. No world-channel dependency.

PartyChatChannel uses a private `action_reply/2` helper to translate manager results into channel callback tuples, avoiding the imported Phoenix.Channel.reply/2 API.

Communications CI explicitly checks global and direct channel authorization, reconnect rate limiting, party membership and client routing. The reconnect test observes the deliberate channel shutdown before joining again.

### Persistent guilds

Guilds, membership and invitations live in PostgreSQL, independent of ephemeral PartyManager and NPC factions. Transaction-scoped advisory lock serializes mutations; unique pilot and name constraints backstop invariants. Guild chat uses private per-pilot PubSub inboxes and exact membership ID checks at delivery; no client-selected guild topic. Ranks leader/officer/member, 50 seats, seven-day invitation expiry, no persistent message history. A leader must transfer before leaving unless alone; last leader departure disbands. Deleting a leader account cascades guild deletion. No treasury, guild bases, territory or shared missions yet.

### Strategic player markers

The authenticated world channel serves a throttled, on-demand compact pilot-contact response only while the system Atlas is open. Party and guild membership grant strategic anchor visibility across sectors; unrelated pilots qualify through same-map 5,000-unit proximity. Active world sessions and unpaused existing voyages are required. The response omits remote course, encounter, inventory and local tactical coordinates. Both Atlas views draw named, color-coded miniatures at diagram-separated anchors; a roster preserves identification at crowded positions. Private deep-space maps remain independent. Cockpit manual remote model basis correction is local +90 degrees around Y; physics and shared +X Orrery geometry stay unchanged.

### Shared Green Starbase interior projection

Private free-flight maps remain isolated. StationPilots reads active sessions and verifies parked ship/session identity and StationInterior pose through MapServer; only a verified docked pilot can request the compact roster. Polling at 2 Hz is presentation-only, with a server throttle and names cached while present. Local procedural avatars interpolate positions and shortest yaw, animate limbs, show names, and are removed on launch/logout. No avatar collision authority or shared combat map is introduced. Local SBS relay carries the projected roster when available; direct helmet transport remains separate. Per-viewer enumeration is a small-population baseline, to replace with a shared station presence index as population grows.

## Deep-space motion reference scenery

The existing server-owned SOL environmental profile is unchanged. The shared desktop/SBS cockpit renderer derives a visual-only open-space debris field from local tactical cells, with deterministic map and region salts. At intensity 0.025 it generates an expected 0.22 small fragments per 240-unit cell, capped at that density; peak Earth orbit remains at 1.1 objects per cell. Open-space fragments reuse the orbital debris material, with sizes 1.5–7 scene units. Their fixed coordinates produce motion parallax from camera translation rather than throttle or heading. The field uses the existing instanced mesh and cell cache, including its camera-clearance filter on batch creation. No object replication, collision, damage, gameplay authority or artificial velocity trails are added. Cabin and docked station rendering remain separate. Manual desktop/SBS validation and full suites are pending.

## Public account theme

`SpaceNovaWeb.Layouts.auth/1` provides the common SpaceNova account view shell for login, registration, verification, resend and password recovery. It uses the title screen's existing artwork, CSS palette and wordmark, while each view retains its own form and route. Public branding is independent of internal OTP application and deployment names. Controller markup tests cover the common shell and protected token pages; visual acceptance and full compilation remain pending.

## 2026-11-26 — Cockpit computer and tactical decisions

- Removed duplicate speed from the floating hull/shield window. Physical dashboard now shows velocity, throttle, context-sensitive target/range or objective and tactical/comms/Atlas/cargo controls. Desktop pointer clicks raycast the physical panel before mouse capture; existing authenticated tactical buttons/commands remain the fallback and share the same request state. Fixed Dart surrender eligibility (formerly Scow-only). Existing headset gaze surrender and flight status remain available; new dashboard tabs are desktop-interactive only in this pass. Own surrender, combat rebalance and full VR tab interaction are separate work. Regression tests added; installed-client and full Mix verification pending.

## 2026-11-26 — Interstellar catalogue foundation

- Added `Core.Universe.StarSystems` and `Core.Universe.Wormholes`: unchanged SOL catalogue, two provisional expansion systems, reciprocal system-local wormhole mouths. Added focused tests and `docs/interstellar-navigation.md`. This is an unwired foundation; existing SOL campaign, NPC balance, saved voyages and live navigation unchanged. Compilation/tests pending.

## 2026-11-26 — Cockpit pointer ownership

- Unified dashboard and mouse-capture pointer routing: unlocked physical dashboard clicks (including blank instrument surface) consume the event before steering capture, target selection or weapon handling. Escape or middle-click releases captured steering; clicking outside the dashboard resumes it. Pending native fallback requests are invalidated on release to prevent delayed recapture. Saved steering preference, throttle, keyboard flight and server authority unchanged. Added source-level routing regression coverage; packaged WebKit/desktop visual acceptance and full test suite pending.

## 2026-11-26 — Green Starbase safe arrival

- Reused cruise-to-station maps now reset the living undocked ship to a server-owned approach 2,000 local units from the hub, aligned with the open bay. An already embedded pose is recovered without additional damage; valid swept wall impacts retain damage and stopping behavior. Reject unsafe saved station poses while retaining valid docking checkpoints. Added pure, map transition and persistence regressions. No hull repair, quest reset, docking bypass or client change. Full compilation and live verification pending.

## 2026-11-26 — Galactic Atlas

- Added a three-scale Atlas (Galaxy, Star System, Local Space), procedural vector Milky Way art, 29 real named systems including SOL, selectable schematic markers, zoom/reset and read-only system inspection. Server sends catalogue once per world join, not on physics ticks. SOL's Orion Spur location is about 26,000 ly from the centre; neighbouring stars are spread for readability and their plotted positions are NOT astrometric. Alpha Centauri includes Proxima. Replaced unwired fictional expansion systems and links with Alpha Centauri and Tau Ceti; no expansion planets or live wormhole travel. Existing local waypoint and SOL travel commands unchanged. Sources: NASA https://science.nasa.gov/solar-system/solar-system-facts/ ; https://www.galaxies3d.org/stars-nearest-data.htm ; https://www.physics.unlv.edu/~jeffery/astro/star/star_table_nearest.html ; https://liveearthviewer.com/stars?focus=proxima-centauri . Test coverage added; full compile, precommit and native visual verification pending. First Run end-to-end user playtest reported complete.

## 2026-11-26 — Galactic Atlas artwork

- Replaced schematic spiral strokes with a local, photographic-style galaxy art layer inside the interactive SVG. Guide rings, system marker coordinates, labels, selection and zoom remain independent of the image. The approved mockup's clean artwork derivative is supplied separately as `spacenova-galaxy-assets.zip`; extract at repository root and commit `apps/spacenova_web/priv/static/images/game/galaxy/milky-way.webp` before publishing a release. Existing native staging recursively copies game images. A missing asset displays a visible warning without disabling marker interaction. No live travel or catalogue changes. Focused renderer test added; native visual acceptance pending.

## 2026-11-26 — Sequential galactic campaign road

- All 29 systems now have a server-owned campaign phase; the first six retain the agreed SOL → Alpha Centauri → Barnard's Star → Sirius → Epsilon Eridani → Tau Ceti order. Later phases are provisional and arranged to reduce crossings on the existing schematic map. The SVG draws 28 directed, dashed planned connections behind interactive markers, labels phases, and shows previous/next systems. First leg gold means next campaign, not available travel. Replaced the provisional Alpha Centauri–Tau Ceti mouth pair with Alpha Centauri–Barnard's Star to match the chain; remaining physical mouths and unlock/transit logic are not implemented. Artwork and all marker positions unchanged. Added catalogue and renderer tests. Full Mix/precommit and native visual verification pending.

## 2026-11-26 — Release regression alignment

- Updated the Atlas HUD markup regression to require only hull and shield in the movable floating ship-status panel, forbid the retired `hud-speed` element and client selector, and confirm the physical dashboard renders actual velocity. No runtime code or UI changes. Existing dashboard model tests cover velocity calculation. Full local release test rerun pending.

## 2026-11-26 — v0.3.8 release compiler gate

- Corrected consecutive `@doc` attributes in `SpaceNova.World` by moving the existing story-event documentation to `story_event/2`. No executable code changed. Release, communications and EC2 package jobs failed at `mix compile --warnings-as-errors` on 8f77b40; fresh CI validation pending. Keep the strict compiler gate and retry the existing v0.3.8 version, not a new patch bump.

## 2026-11-26 — SOL / Alpha Centauri wormhole flight lab

- Added an isolated development-only `/dev/wormhole` LiveView and a server-owned deterministic transit model. Existing FlightControls emits signed input; Three.js renders curved, narrowing sections, luminous filaments, guide rings and the exit from server-provided geometry. Lab steering is lateral pitch/yaw, not yet full ship attitude physics. Exposure bypasses shields: cumulative hull loss floor(t + 0.025*t²), t in seconds, plus 12 HP/s of wall contact. 9,600-unit tunnel at 240 units/s takes about 40 seconds at full thrust; zero hull destroys the simulated ship, abort retains simulated damage. Tests cover exposure, stationary destruction, forged input, wall contact, steering and abort. No pilot persistence, live warp authorization, destination map transfer, native cockpit or SBS integration; production routing remains disabled. Full Mix/Node and visual lab validation pending.

## 2026-11-26 — Wormhole boundary breach and ejection

- Removed the simulated tunnel wall clamp. Three continuous seconds outside the geometric radius triggers SOL entrance ejection, with ordinary accelerating hull exposure and 12 HP/s wall damage continuing through the recovery window. Steering back inside resets the countdown, never refunds damage. Zero hull wins over ejection or arrival. Voluntary abort also returns to the origin. Returned simulated ships stop taking exposure damage and have a server-owned ten-second re-entry cooldown; retry preserves current/max hull and shields while resetting the new transit timer. Lab shows boundary warnings, red viewport edge, countdown and re-entry controls, with a return-facing camera pose. Added core tests for breach/recovery/ejection/cooldown/retry/destruction/exit rejection. Still an isolated development lab: browser refresh explicitly resets the simulated ship; persisted disconnect recovery, live ship damage settlement and actual system transfer remain unimplemented. Full Mix/Node and visual validation pending.

## 2026-11-26 — Wormhole visual and piloting refinement

- Replaced static wall colors with animated procedural plasma, flowing particle filaments, stronger cyan/gold 3D guidance rings, and a luminous exit ring instead of an opaque disc. Successful arrival reveals a procedural Alpha Centauri binary-star sky preview via a short fading transition; ejection/abort shows a SOL exterior preview. Neither changes actual pilot location. Increased centerline bends (740/480 units) and narrowed minimum radius from 350 to 270 units; geometry sampling doubled to 193 sections. Server still owns all geometry, collision, exposure and ejection; damage/cooldown constants unchanged. Added clearance telemetry and regressions for unsteered failure, steered success, mesh UV seam and arrival scene gating. Isolated lab only. Native/SBS and persistent transfer remain deferred; visual/GPU and full Mix/Node verification pending.

## 2026-11-26 — Sharper wormhole turns

- Increased horizontal/vertical bend amplitude to 980/620 units and frequencies to 4π/7π, with five narrower choke points (minimum radius 230; entrance/exit remain 460). Existing 193-section geometry, steering authority, throttle, turbulence, exposure and ejection rules are unchanged. Renderer consumes the revised server geometry automatically. Strengthened geometry and unsteered-ejection regression; existing centerline steering regression retained. Independent numerical mirror: full-throttle unsteered ejection at 6.5 seconds; steered arrival at 40 seconds with 220/300 hull, minimum clearance about 68 units. Actual ExUnit and manual flight validation pending. Development lab only.

## 2026-11-26 — SOL frontier wormhole location

- Moved the SOL-side Alpha Centauri mouth to (-84,000,000, +35,000,000, 0) compressed game-km, radius 91 million, approximately 8.2 million beyond Pluto's orbital ring at west-southwest on the overhead Atlas (positive Y is down). The paired Alpha Centauri mouth is unchanged. Navigation publishes charted mouths with transit_available false. Both overhead and 3D Atlas display a distinct locked wormhole marker, selectable as its exact server-owned approach waypoint using existing SOL navigation; no jump or live portal interaction granted. Hidden in inner focus. Added placement and selection regressions. Full runtime validation pending; tunnel remains development-only.

## 2026-11-26 — Correct SOL wormhole bearing

- User corrected the mouth direction to east-southeast to align with the schematic Galactic Atlas. SOL mouth now (+84,000,000, +35,000,000, 0) game-km; radius and Pluto clearance unchanged. Updated placement and selection regressions. Paired mouth, transit lock and flight lab unchanged. Full runtime verification pending.

## 2026-11-26 — Opt-in remembered login

- Browser: unchecked by default; signed 30-day HttpOnly SameSite=Lax cookie (Secure on HTTPS), restores verified existing session, removed on logout. Desktop: distinct 30-day native-purpose credential exchanged at /api/native/resume for existing 900-second game-socket token. No password or bearer stored in web storage. Native vault scoped to validated server origin (Linux Secret Service via secret-tool; Windows Credential Manager). If unavailable, manual login works and user is informed; no plaintext fallback. Session rotation on login, logout and password reset revokes remembered credentials; resume does not extend their expiry. Offline logout clears local vault where available but cannot guarantee server revocation. Existing single-session-per-account policy unchanged. Added browser/native API, transport, markup and vault wrapper regressions. Full Mix, Node, Cargo and Linux/Windows vault validation pending; requires updated server and native build.


## 2026-12-01 — Station identity and forward base docking

Docking is keyed by a canonical station identifier owned by `Core.Universe.Stations`, never by a map, a session or a planet body. The namespace is `sol:starbase:green` for the independent starbase and `sol:base:<body>` for the nine planetary forward bases; `Stations.dockable_forward_base?/1` lists the bodies whose berths are open, currently Mercury alone. Opening another body's berths is that list plus its own approved interior layout and NPC assignments, with no change to the docking lifecycle.

Invariants:

1. One map owns at most one station. A private deep-space region can only hold the independent starbase, and only while the once-per-second Navigation presence cache confirms its SOL waypoint; a shared planetary region only ever holds that planet's own forward base, which is a permanent fixture of it. `candidate_station_id/1` answers which station a map could berth at and is used by the manual request and the saved-berth restore, both of which then verify live against Navigation, so neither depends on the rendering cache. `docking_station_id/1` answers which station's geometry is live this tick and is used by the automatic hold and the world snapshot.
2. `Core.World.Entity` carries `docked_station_id`, set when a ship is parked and cleared on launch. The berth is never inferred from the map or from the ship's position. `docking_status/4`, the parked ship report, the world snapshot's `station_avatars`, and the `station_docked` / `station_launched` / `station_docking_started` / `station_docking_cancelled` events all report it.
3. The five-second automatic hold is unchanged and still runs entirely in the map process. A hold records the station it started at; if the map's live station changes underneath it, the hold is void rather than inherited. Eligibility is re-tested every tick and the station's live authorization is re-checked immediately before the ship is parked.
4. A forward base keeps the protected bounding-sphere hull that `Core.World.StationSafety` enforces, dockable or not. `Core.World.ForwardBaseDocking` adds only a berth envelope: the spherical shell from the 600 km hull surface out to 120 km beyond it. The swept-hull test runs before docking is considered, so a high-speed arrival registers its impact and speed-dependent damage first and can only begin the hold once that impact has stopped it. Docking is never a cheaper arrival than flying there. The V1 refinery hull has no modelled bay aperture, so the envelope is the full shell rather than an approach corridor; station-specific corridors arrive with station-specific interiors.
5. Parking normalizes the pose to 20 km of hull clearance on the bearing the pilot arrived from, and is idempotent so a restored berth does not drift. The clearance is load-bearing: `SpaceNova.PilotLocation` refuses to save or restore any planetary pose that `StationSafety` reports as inside a station hull, and a berth resting on the collision boundary has zero clearance, so it would be dropped on logout.
6. Launch releases the ship at 800 km of hull clearance, radially outward from the planet through the station and facing away from it. That is outside the hull, outside the berth envelope so an idle pilot is not immediately re-docked, and clear of the planet's exclusion sphere on every registered body. The release bearing is deliberately not the pilot's arrival bearing: a station orbits close enough to its planet that releasing a pilot who moored on the planet-facing side along their own approach can reach the exclusion sphere.
7. Authorization is station-specific. The starbase keeps its live `green_starbase_nearby` / idle / no-encounter check in the pilot's own private region. A forward base requires the map to be that planet's orbital region — which a session can only reach through an authorized orbital entry, so map membership already proves presence — and re-reads Navigation anyway, so a pilot mid-cruise or inside a tactical encounter can never acquire a berth.
8. A durable berth records its station identifier alongside the pose, and is only ever written, and only ever read back, where the server's own station geometry still agrees with the pose in the matching map. A record naming another station does not restore here. A record with no identifier predates station identity and is read as Green Starbase, which is the only station that could have written one.
9. Green Starbase owns the shared attendant roster, the mission office and every kiosk transaction. A forward base reuses the interior geometry and walking controls for this milestone and inherits none of that: dialogue, purchases, refits and the scripted hull patch are refused with `:station_services_unavailable`, and the snapshot carries no attendants for a planetary region. The interior architecture is otherwise unchanged and ready for per-station layouts and permanent assignments.
10. Shared interior presence is scoped by station identifier, not by map. `SpaceNovaWeb.StationPilots` reads each active session's MapServer-verified parked pose, which reports that berth's own station, and keeps only the pilots whose station matches the requester's. Pilots berthed at the same station see each other even though the starbase exists separately inside each pilot's private region, and pilots at different stations never appear in each other's interiors.
11. Campaign docking objectives are Green Starbase objectives. Both paths that can satisfy one — the live `station_docked` event and the offline-dock reconciliation at join — require the berth's station to be `sol:starbase:green`, so a forward base berth is a flight event and nothing more.
12. `StationSafety.warning/2` reports `station_kind` and `docking_available` for a forward base. `docking_available` states only that the station accepts pilots at all; the stop, the stationary check and the live authorization are what dock a ship, so proximity never implies clearance.

Client presentation only: `station_identity.mjs` maps an identifier to display text and never infers a station from a position, a map or a planet. The docked panel, launch button, auto-dock countdown and collision banner take their station name from the server's own identifier, and the panel hides the Green Starbase service directory at a station that has no crew.

Automated coverage executed against this milestone: `apps/core` 374 tests, `apps/spacenova` 110, `apps/spacenova_web` 120 and 621 JS tests, 0 failures, with every app compiling cleanly. Invariants 8, 10 and 11 are enforced in `apps/spacenova` and `apps/spacenova_web`, whose suites confirm compilation and no regression but contain no test aimed at the forward-base branches specifically; those branches are covered by review and by their `apps/core` counterparts. The berth-clearance dependency in invariant 5 is pinned in `forward_base_docking_test.exs` precisely because the module that enforces it cannot be reached from `apps/core`.

Not run as a unit: `mix precommit`, whose `format --check-formatted` step cannot pass repo-wide — 84 of 113 `apps/core` files were already unformatted under the CI-pinned Elixir 1.18.4 before this milestone, and no pre-existing file was reformatted here. Not performed: any manual verification of this milestone, including the in-cockpit approach, dock, interior walk, launch and docked reconnect at Mercury, the two-pilot interior check, and the SBS headset view.

### Station interior visibility (2026-12-01)

The interior is drawn client-side and its visibility is keyed on the berth's station, never on the map identifier's shape. `stationInteriorVisible/1` drives the shared desktop/SBS viewport and `pilotBerthedInWorld/2` drives the headset client's docked state; both require a server-confirmed berth, and both accept it on the strength of the station the server reports for that berth. Neither holds a list of dockable stations: that policy lives in `Core.Universe.Stations` and reaches the client only as a station identifier on the pilot's own parked avatar. A snapshot that reports no station predates station identity and can only be Green Starbase, so the private free-flight region remains an accepted fallback.

This replaced a gate that matched the map name against the private deep-space region, which no shared planetary region can satisfy, so a correct Mercury berth rendered no interior at all until it was fixed.

### Station-scoped attendant rosters (2026-12-01)

`Core.World.StationAttendants` keys its rosters by canonical station identifier. A contact id is local to its station and is not a global character registry, so every lookup is scoped: `public/1` replicates one station's roster with the world snapshot, and `talk/5` resolves a post only within the roster of the station the pilot is actually berthed at. A station with no roster yields an empty list rather than falling back to another station's staff.

Appearing in a roster grants no service authority. Dialogue is read-only and scripted — an unlisted topic is refused — while kiosk purchases, refits and the scripted hull patch remain gated on `Stations.attendant_services?/1`, which is Green Starbase alone. A forward base can therefore hold conversational posts without any ability to move credits or ship condition.

Character models follow the same rule on the client: `stationCharacterAsset/1` resolves a model by station identifier plus contact key, taken from the server's own roster entry. A flat contact-id lookup would eventually dress one station's staff in another's model, and a post with no entry keeps the procedural figure, which is the default appearance.
