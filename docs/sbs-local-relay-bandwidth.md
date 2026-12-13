# SpaceNova — SBS Local Relay and Bandwidth Budget

**Status:** Stage 0 instrumentation implemented; secure LAN relay NOT implemented.
**Branch:** `star_base`. No new branches, automatic EC2 deployment or `mix format`.
**Rule:** EC2/Phoenix remains authoritative for all player identity, navigation, movement, combat, damage, inventory and persistence.

## Architecture audit

- The Tauri client ships a locally built Three.js renderer, JS modules, CSS and graphic assets.
- The desktop world Channel joins with `stream: "delta_v1"`, applying sparse state deltas after a full join/resync.
- The current phone `/helmet` page separately opens the Phoenix `helmet:viewer` Channel and receives full `world_state` snapshots and a full initial snapshot. This creates redundant remote traffic when the server is EC2.
- The paired phone downloads its own renderer assets from the web origin serving `/helmet`. Those are LAN transfers only when using local Phoenix.
- Existing Tauri Rust `native_loopback` is a narrow whitelist for local login/refresh/logout requests, NOT a LAN file server or unrestricted proxy.

## Stage 0 — in-client bandwidth probes (implemented)

The desktop and phone expose `window.SpaceNovaBandwidth.snapshot()` in their respective browser consoles.
The probe records only event names, message counts and UTF-8 JSON PAYLOAD byte estimates, not credentials, game-state objects, raw messages or player IDs.
Capture at least 30 seconds in each situation: idle Atlas, cruise, asteroid-belt free flight, combat, and disconnect/reconnect.
Inspect `receivedBytesPerSecond`, `sentBytesPerSecond`, `window`, `total` and `byEvent`. The phone's `helmet_control/world_state` count reveals duplicated snapshots.

**Important:** These are diagnostic estimates, NOT actual EC2 egress numbers. They omit WebSocket framing, TLS, compression, heartbeat frames, HTTP assets and TCP retransmissions.
Compare against the real proxy/network counters or EC2 CloudWatch egress using the same test interval.

## Stage 1 — secure local asset distribution (not yet implemented)

A native, explicitly enabled laptop-hosted LAN endpoint should serve only the immutable, bundled headset asset manifest (hashes, strict file allowlist, MIME types and cache headers).
Do not permit arbitrary filesystem reads, arbitrary URL forwarding, dynamic command execution, or bearer token exposure.
Phone browser motion sensors require a secure context. Investigate trusted LAN HTTPS certificate provisioning; never silently fall back to plain HTTP, disable TLS validation, or ship an unauthenticated listener.
Use a versioned manifest and offline cache. A locally authenticated WebRTC transport may be an alternative if trusted browser HTTPS cannot be provisioned cleanly.

## Stage 2 — authenticated read-only state relay (not yet implemented)

The laptop will keep a single authoritative Phoenix world connection and apply the existing `WorldStreamDelta` pipeline.
The LAN relay sends only a whitelisted view for the current pilot: pose, relevant visible entity transforms, collision warning presentation, docking visuals, laser effects, and the environment profile.
Never forward the full game snapshot, other pilots' private data, commerce/inventory, service tokens or arbitrary server events.
The S21 runs its own stereo renderer and head tracking; it must not submit combat or motion authority through this relay.
Use ordered sequence numbers, bounded queues, dropped stale updates, explicit resync after gaps, authenticated device pairing, per-session revocation, and fail-closed disconnection.
Pair tokens must be random, short-lived, single-use and separate from the pilot's EC2 credentials. LAN binding is explicit opt-in.

## Stage 3 — pre-EC2 release gate

1. One remote game connection per pilot in normal local-relay mode.
2. Phone makes zero direct EC2 game/asset requests; verify with network isolation, not merely static code inspection.
3. Phone obtains all game JS/models/textures from the local authenticated manifest; no refetch on Atlas/cockpit toggling.
4. Reconnect/region transition recovers state without duplicates or stale collisions.
5. Phone sees no private cargo, credentials, arbitrary server contacts or mutation commands.
6. Benchmarks include idle, cruise, dense asteroid belt, combat and a 30-minute session with realistic NPC count.
7. Define numeric bandwidth budgets from the measured results, including peak and sustained bytes per pilot; fail CI/performance checks on regression.

Do not move this milestone to EC2 production until the local secure relay and network acceptance tests pass. Keep the old direct helmet path as an explicit development fallback only during migration.

## Reading the stage-0 estimates

On the laptop, open **NET** at the bottom-right of the Tauri game window.
On the headset, use `window.SpaceNovaBandwidth.snapshot()` in the browser console
to inspect the JSON payload estimates collected during play. The SBS cockpit
has no per-eye RX/TX readout.

## S21 headset layout

SBS cockpit telemetry now uses at most 55% of the per-eye width (desktop
retains 75%). NAV and the FLIGHT / CONTACTS / SPACE gaze panel, CLOSE,
RECENTER and tabs are proportionally smaller and moved apart so they do not
obscure instrument text. Gaze dwell timing is unchanged.

On a local dev Phoenix server, pull the updated `star_base`, rebuild assets,
restart Phoenix, and close/reopen the Galaxy S21 `/helmet` browser tab. If
the page remains unchanged, clear that origin's browser cache before
re-pairing; the phone does not need a rebuilt Tauri installer.

## Direct headset sparse-stream experiment (Stage 0b)

The S21 showed ~19.4 KiB/s incoming JSON while stationary. The existing headset channel was transmitting a complete world-state map on every tick. The delta-v1 optimization now sends one initial snapshot and only changed fields thereafter. No-op updates are suppressed with periodic clock updates. The phone reconstructs its state using the same WorldStreamDelta algorithm as the desktop and can request an authenticated, rate-limited resync after a gap. This is an interim improvement, NOT the complete secure LAN relay: the headset still contacts the server directly. Compare steady RX readings after rebuilding both phone assets and the local Phoenix server. Do not claim measured savings until the Galaxy S21 is retested.


## Stage 1a — Tauri → Galaxy TLS-only LAN proof (implemented)

The native Tauri launcher has a new opt-in **SBS relay test**. It starts a
restricted HTTPS listener **only** after a local user clicks Start, and only
on a single explicit private LAN IPv4 address (`SPACENOVA_SBS_BIND`, port
4455 in the developer script). It reuses the phone-trusted mkcert certificate
and never falls back to plaintext. The existing login bridge, Phoenix stream,
and HMD rendering are untouched.

The launcher presents a ten-minute, one-time, 192-bit random invitation in
an HTTPS **fragment**. The phone loads a bundled static TLS proof page, clears
its fragment, and sends its token in an Authorization header to a single
allowed POST endpoint. Tauri consumes the token and reports **Phone verified
over local HTTPS**. The listener accepts no other routes, no uploads, no
arbitrary file paths, no CORS and no game commands. Stop or closing the client
terminates the listener. Re-pairing requires a new token.

Try using `bash clients/tauri/scripts/dev-sbs-relay.sh` from the repo root,
then click **SBS relay test → Start secure LAN test** in the Tauri launcher;
copy the resulting one-time URL to the S21 on the same Wi-Fi. The phone's
Android browser must trust the cert's issuing CA and the certificate must
include the laptop's private IPv4 SAN. If this cannot be verified, fail
closed instead of bypassing a certificate warning.

**Important:** This is a transport/authentication proof, **not** the finished
local relay. It does not yet send any world-state delta or locally hosted
graphical asset. Existing `/helmet` remains connected to Phoenix until the
scoped LAN state relay, local static asset manifest, and isolation tests pass.
The next implementation step should use the established trusted LAN channel
and migrate the phone to the filtered state stream, not copy or multiplex
another full Phoenix connection.

## Minimal S21 setup and in-place relay result

The Phoenix `/helmet` landing page displays only **Enter VR** and
**Test Local Relay** as its primary controls. Enter VR requests sensor access
and fullscreen from the same user gesture, avoiding a separate head-tracking
button. Head tracking still requires a secure browser context and browser
permission if prompted; if unavailable, the phone may continue rendering
without head pose. Advanced calibration remains controlled from the laptop;
recenter remains available via the headset screen button and gaze.

The headset **Test Local Relay** control checks the opt-in Tauri Stage 1
TLS listener. Copy the ten-minute invitation using the Tauri launcher; tap
the phone's relay button. It first tries the clipboard from the tap, or
displays a small link-paste field only if clipboard access is unavailable.
Only HTTPS on port 4455, the `/relay-check` path, the same private
IPv4 as the current `https://<laptop-ip>:4443/helmet` page, and a
48-character one-time token are accepted. A hidden iframe loads that TLS
proof page, whose **same-origin authenticated POST** consumes the token.

The Tauri proof page sends a boolean message to its same-laptop port-4443
parent. The headset checks both the expected source window and exact
origin; **only a successful authenticated proof** turns the button into
**PASSED**. A failed, expired, or unreachable test shows **NOT CONNECTED**
and permits retry; merely loading the page or pressing a button never
counts as success. No pilot credentials, game state, or token appear in the
message. This is still only the link test—not a working world-state relay.


### Stage 1 launcher-origin fix (Linux / WebKitGTK)

If the bundled Tauri launcher displays `Unable to read relay status:
Networking preferences are available only in the local launcher`, no LAN
listener or invitation has been created. A second Rust origin test was using
`WebviewWindow::url()`, which may disagree with the actual local IPC
request origin on WebKitGTK. The listener's commands now rely on Tauri's
**local-only, main-window** IPC capability to authorize the originating
request, plus an independent native `main` window-label check. Remote
websites have no native permission; **no remote capability** was introduced.
Restart the rebuilt Tauri application for this native Rust fix to take effect.
The ordinary `/helmet` page on port 4443 still cannot generate invitations.


## Stage 1b — Integrate link proof into the existing headset QR

**Implemented in the native game HMD panel.** The removed Tauri launcher relay
modal and its manual copied URL were removed. Opening **PILOT HMD** in the
compiled Tauri client now starts the restricted TLS listener while requesting
the existing Phoenix pairing code. One QR contains both, with the Tauri
one-time challenge only in a URL fragment. The S21 pairs with Phoenix and
then automatically opens an isolated HTTPS iframe to the local Tauri listener
and consumes the challenge, reporting the boolean result. Tauri requires no
prior phone address and learns the peer address from the inbound socket.

The small HMD status shows `LOCAL LINK / AWAITING PHONE` and later
`LOCAL LINK / VERIFIED`. Once Phoenix reports an authenticated headset
connection, **CHECK LINK** re-reads the native verification state. This
button checks the completed one-time proof; it does not send a new latency
probe or transfer world state. Existing game-state authority and SBS rendering
are unchanged.

Use `bash clients/tauri/scripts/dev-sbs-relay.sh`, sign into the Tauri
client, open Atlas → PILOT HMD, and scan its QR. The existing phone page must
be reachable at trusted `https://<same-laptop-IP>:4443/helmet`; the local
listener binds to that IP on port 4455. A mismatched or untrusted address
leaves Phoenix pairing intact but skips the LAN test. **No global automatic
listener** is opened at app launch; the pilot must open the HMD panel first.


### Existing saved headset registrations

Opening PILOT HMD in the native client while a headset is already registered
also starts the opt-in LAN listener and shows a small **reconnect QR** beside
the paired-device details. It points to the existing Phoenix `/helmet` page
with **no new `pair` code**, only the LAN proof fragment. The S21 must still
have the saved authenticated Phoenix headset credential. After it verifies
that credential, the phone automatically sends the one-time native proof and
the laptop status changes to `LOCAL LINK / VERIFIED`. This avoids forgetting
an otherwise working headset just to test LAN transport. The QR disappears
from the paired panel once the proof succeeds.


### Rustls TLS CryptoProvider startup regression

When both `aws-lc-rs` and `ring` are active in the desktop's transitive
Rust dependency graph, rustls 0.23 cannot select a default process-wide
provider for `ServerConfig::builder()` and panics before the relay listener
starts. The native HTTPS-only LAN probe now constructs its `ServerConfig`
with `builder_with_provider(rustls::crypto::ring::default_provider())`
plus safe TLS protocol versions. This does not alter the cryptography
provider chosen by other Tauri libraries and never falls back to HTTP.

The CI suite contains a focused native test for provider construction and
an additional source-level check to prevent reintroducing the ambiguous
builder. To apply the fix, pull `star_base` and restart/rebuild Tauri;
restarting Phoenix or refreshing the S21 page alone cannot fix a Rust
process panic. Normal Hex advisory warnings are separate from this panic.


## Stage 2 — Authenticated local world snapshots (flight-only cutover)

The compiled Tauri client now uses the **existing authoritative
`delta_v1` world stream** to publish a bounded, read-only visual world
projection through the already verified LAN listener. It does not open
another upstream world subscription. The native IPC command
`publish_sbs_relay_world` is limited to the local Tauri main webview and
performs an independent field allowlist, entity-count cap (256) and payload
cap (256 KiB). A single latest snapshot replaces the previous one; slow
phones do not cause a growing queue.

After the one-time HTTPS proof on port 4455, the trusted relay iframe gets
a **separate ephemeral session bearer** in its response body. This bearer
never appears in a URL, QR, a Phoenix payload, the parent page, logs or
any `postMessage`. The iframe long-polls `GET /relay/state?since=N`
over LAN HTTPS with that bearer, and sends only the filtered map and
sequence number to its verified `https://<laptop-IP>:4443` parent.
The parent checks the iframe's exact `Window` and `Origin` before
accepting state. Empty periods receive a 204 heartbeat; the session
expires and can be revoked when the local service stops.

The HMD stays connected to `helmet:viewer` for pairing/mode changes,
navigation hints, encounters, surrender and laser effects. **Only after**
a valid LAN snapshot containing the authenticated player's ship is
rendered does the headset request
`relay_stream_mode: local` from Phoenix, suppressing its separate
`world_delta`/snapshot feed. On LAN failure or missing heartbeat the
phone requests `relay_stream_mode: phoenix`, receiving a fresh
server-authoritative snapshot and resuming the normal delta baseline.
The opt-in LAN stream continues after the pilot closes the HMD setup
panel, but an unverified temporary invitation is revoked on close.

**Pilot scope for this first cutover:** while docked and walking inside
Green Starbase, remain on the established Phoenix world feed until
station-specific pose and interaction visuals have equivalent LAN
coverage. World simulation and all flight/combat commands still belong
to the laptop's authenticated Phoenix session; the headset cannot
control anything on the game server.

This first cutover removes the redundant **phone world-state feed**,
not all phone internet usage. The phone still downloads the current
headset JS, CSS and static imagery from Phoenix and keeps a lightweight
control WebSocket. Moving versioned assets to the local Tauri relay is
a separate, subsequent milestone. Do not deploy to EC2 before the
Galaxy S21 on-device test confirms fallback, restart, region switches
and traffic measurements.

## 2026-11-25 — Installed headset relay: no command-line configuration

- Opening the HMD panel selects the already discovered private HTTPS headset IPv4 and binds port 4455 on that exact interface. The optional developer bind override must match. No wildcard/public/loopback bind, no listener at app startup, no TLS downgrade. Existing trusted local Phoenix certificate/key are discovered in the standard app config directory or the existing ~/SpaceNova checkout. A native Certificate setup button selects and validates a certificate/key pair once and saves only local file paths; retry requires no relaunch or environment variables. Existing Phoenix pairing is preserved on relay failure.
- The trusted HTTPS phone page on the same LAN IP:4443 and phone CA trust remain prerequisites for the optimized local stream. Public EC2 phone origins retain direct Phoenix connectivity; fully automatic trusted certificate provisioning and local asset serving for arbitrary installations remain separate work. No secrets bundled or transferred. Added Rust address validation and native markup/IPC checks; full builds and Galaxy acceptance pending.



## Production native gateway — stage 1: address separation

When the native client uses a non-loopback multiplayer origin, the remote
Phoenix node's network interfaces are **not** the laptop's interfaces.
The HMD panel now labels the existing public QR as direct server pairing,
ignores server-provided LAN suggestions in this mode, and disables the
legacy relay startup that assumes local Phoenix serves /helmet on 4443.
Direct server pairing and existing local-loopback development are preserved.

A local-only Tauri command obtains a private IPv4 route-source suggestion
without transmitting a UDP packet. The panel displays the proposed laptop
HTTPS origin separately; it never makes an unhosted address a pairing QR.
This is route-based discovery, not complete interface enumeration, and VPNs
or multiple NICs can select the wrong source. The next stage must support
explicit selection and verify that the phone can reach the local interface.

Remaining: package the phone renderer, serve its assets and authenticated
read-only APIs on a TLS-only local gateway, define the production pairing
and control bridge without leaking pilot credentials, and test the full
phone-to-laptop path before switching the QR to the local origin. No public
origin wildcard or TLS bypass is allowed. Do not change the production
deployment until the new client path passes end-to-end tests.


## Production native gateway — stage 2: TLS asset smoke test

With either a local or remote native game server, PILOT HMD offers a separate TEST LOCAL GATEWAY
button and explicit private IPv4 input. The existing certificate picker is
used for the laptop's own trusted certificate and matching key. A TLS-only
listener binds the selected local address on port 4460, independent of Phoenix HTTPS on 4443 and the legacy telemetry listener on 4455. It serves a diagnostic
/helmet page and a dedicated build-time headset JavaScript bundle. The phone
checks secure-context status, WebGL2 availability and that the actual
HelmetClient module loaded. No pilot tokens, world state, arbitrary filesystem
paths, native IPC or upstream proxy are exposed. Only exact GET routes are
accepted. The diagnostic listener is stopped on closing the panel and expires
after ten minutes. The separate direct Phoenix pairing QR is unchanged.

This does not initialize the renderer, authenticate the phone, or serve its
models yet. Those steps remain gated on the production pairing protocol.
The local certificate must cover the selected IP and be trusted on the phone.

The diagnostic has its own button and status, separate from CHECK LINK.
Local Phoenix may remain running on 4000/4443 while the native client
serves /helmet on 4460. The legacy proof iframe still trusts only the
4443 parent and is deliberately unchanged until authenticated gateway
integration is implemented. A QR on 4460 is not a pairing invitation.

## Stage 3: local invitation and authenticated diagnostic session

The native gateway on 4460 now generates a random 192-bit invitation in the
QR fragment. The phone clears the fragment, redeems it once using a same-origin
HTTPS bearer request, and verifies a distinct random session token. Neither
token is a Phoenix pilot credential or persisted in browser storage.
The listener, invitation and session share a ten-minute lifetime. Closing
the panel or starting a new gateway revokes both secrets and stops the
listener. Desktop status shows local pairing without exposing the invitation.
The only authenticated API is a diagnostic session check; there is no
gameplay authority or world telemetry on 4460 yet. Legacy 4443/4455 behavior
remains unchanged. Phone refresh requires a fresh QR. Test valid enrollment,
replay rejection and panel-close revocation before adding the renderer and
world stream. Local session pairing is not server-side headset enrollment.


## Stage 4: authenticated visual-world diagnostic on 4460

The existing native desktop publisher now also supplies the dedicated
gateway with its Rust-sanitized visual projection. Only an authenticated
local session can GET /helmet/world?since=N. The gateway retains one
bounded snapshot, uses a separate sequence counter and wakes waiting
requests on publication. Idle polls return 204 after four seconds.
No additional Phoenix connection or pilot credentials are introduced.
The diagnostic shows frame count, map identity, tick and entity count.
It still expires after ten minutes and stops when the panel closes.
This is not yet SBS rendering or a replacement for the legacy viewer.
Verify phone certificate trust before transmitting live world data;
a browser secure-context flag alone does not prove certificate trust.

## Stage 5: flight-only local SBS rendering

The 4460 phone reuses HelmetClient and StereoSpaceView without starting a
Phoenix connection. The desktop explicitly supplies pilot identity and
cockpit/standby state to gateway frames only. ENTER VR invokes existing
fullscreen and local tracking. Missing or stale own-ship state stops
rendering. Paired sessions survive panel close; STOP LOCAL HEADSET revokes.
Ten-minute lifetime remains. Station interiors, server gaze actions,
full asset delivery and certificate onboarding remain separate work.
Verify trusted TLS before scanning a real session QR.

## Stage 5 follow-up: flight scenery

The local gateway now forwards explicitly projected solar navigation for the
Green Starbase, planetary previews and visual-only environmental profiles.
Rust independently allowlists these fields, and the phone replaces its visual
navigation on every snapshot, clearing it on departure. No new Phoenix
subscription or headset credential is required. Station interiors remain
outside this fix. Test starbase arrival and departure on the installed client.
