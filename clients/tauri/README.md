# SpaceNova desktop launcher (Tauri 2)

> **Current rename-branch behavior:** the launcher shows Game content at 0% while waiting for a publishing source. Play is hidden, and the manual EQG picker has been removed. The published-content gate intentionally remains closed until a real catalog/download implementation is available. Account and network controls remain available. Earlier descriptions of hosted gameplay and manual local installation below are historical.

This is the first, server-hosted SpaceNova desktop client for Pop!_OS and
other supported Linux desktops. The launcher UI is bundled in the app, but
the game remains served over HTTPS from the authoritative Phoenix server.

By default, the launcher connects to `https://spacenova.info`.
It offers **Launch game** (`/play`), **Create pilot account** (`/register`),
and **Visit homepage** (`/`). A previous server origin saved inside the
client's local storage takes precedence; edit the server field to switch
between local and remote environments.

There is also a **Use local server** shortcut for `http://127.0.0.1:4000`.
The launcher permits public HTTPS port 443, optional direct HTTPS port 4000, and localhost HTTP port 4000. It refuses
credentials, paths, query strings and fragments in the server-origin field.
It navigates the *top-level webview*, so Phoenix handles the session cookie,
CSRF token, LiveView and `/socket` game channel normally. Remote HTML and
JavaScript receive **no native Tauri capabilities**.

The desktop client does not embed the Elixir server or PostgreSQL. It also
does not yet package the Three.js cockpit assets locally. A standalone
asset-bundled game renderer is a future milestone.

## Local development on Pop!_OS

Install the Linux build dependencies (only needed once):

```sh
sudo apt update
sudo apt install -y libwebkit2gtk-4.1-dev build-essential curl wget file \
  libxdo-dev libssl-dev libayatana-appindicator3-dev librsvg2-dev
```

Install Rust via https://rustup.rs/ and Node.js / npm as necessary.

To test the registration flow against your local Phoenix server:

```sh
cd ~/SpaceNova
SPACENOVA_LOOPBACK_ONLY=1 SPACENOVA_DEV_HTTPS=0 mix phx.server
```

In a second terminal:

```sh
cd ~/SpaceNova/clients/tauri
npm install
npm test
npm run dev
```

Select **Use local server** and then **Create pilot account**. The local
verification email is displayed in the development mailbox at
`http://127.0.0.1:4000/dev/mailbox`. Follow its link and sign in. The
browser-login session is separate from a normal Firefox profile.

You can also enter `https://spacenova.info` to access the deployed site.
Registration there is disabled until production email delivery is configured.

For local TLS, set up mkcert as documented in the umbrella project and run
Phoenix with `SPACENOVA_DEV_HTTPS=1`, then enter `https://localhost:4000`.
HTTPS replaces HTTP on port 4000; restart Phoenix when switching protocols.
The default development listener is HTTP-only. The current EC2 deployment uses Caddy on public HTTPS 443 and forwards to localhost Phoenix on port 4000.

## Easy desktop build and release manager

From the root of the `story_line` checkout on Pop!_OS:

```sh
cd ~/SpaceNova
./scripts/spacenova
```

The menu can run tests, build Linux installers, trigger a Windows `.exe`
build on GitHub Actions, download its installer, view build status, prepare
a version bump, or trigger a signed release. Each action is also available
directly as a command:

```sh
./scripts/spacenova test
./scripts/spacenova linux
./scripts/spacenova windows
./scripts/spacenova status
./scripts/spacenova download
./scripts/spacenova version 0.3.1
./scripts/spacenova publish 0.3.1
```

For GitHub commands install and authenticate the GitHub CLI once:

```sh
sudo apt install gh
gh auth login
```

`download` selects only a successful Windows installer for the checked-out
commit, then extracts it into `clients/tauri/dist/windows-X.Y.Z/`. If GitHub
is still building, inspect `status` and retry `download` after success.

For signed updates, run `version X.Y.Z` and follow the printed test, commit,
and push instructions before running `publish X.Y.Z`. This second command
checks for uncommitted tracked edits, is synchronized to `origin/story_line`, and
has no existing release of the same version. It asks you to type `PUBLISH`
before triggering the signed workflow. Configure `TAURI_SIGNING_PRIVATE_KEY`
and `TAURI_SIGNING_PRIVATE_KEY_PASSWORD` **only as GitHub Actions secrets**.
The helper never reads or prints them, and ordinary Windows test installers
do not require signing credentials. Version `0.3.0` may be published using
`./scripts/spacenova publish 0.3.0` once its secrets are configured.

## Build and distribute

```sh
cd ~/SpaceNova
git pull --ff-only origin sbs
cd clients/tauri
npm install
npm test
npm run build
```

Linux installers are placed in:

- `src-tauri/target/release/bundle/deb/*.deb`
- `src-tauri/target/release/bundle/appimage/*.AppImage`

The `sbs` workflow also uploads both installers as a GitHub Actions artifact
when client files are changed. GitHub Actions artifacts may require sign-in
and are not the same as a public release download.

Linux Tauri uses WebKitGTK. Verify that login, browser navigation, Three.js
WebGL, fullscreen, pointer lock and SBS rendering work on the real laptop.

If an NVIDIA / Wayland system produces flickering or a blank WebKit window,
try `WEBKIT_DISABLE_DMABUF_RENDERER=1 npm run dev` as a diagnostic only.

To keep Rust build output outside the Phoenix watcher scope:

```sh
export CARGO_TARGET_DIR="$HOME/.cache/spacenova-tauri-target"
```

Setting `CARGO_TARGET_DIR` changes the binary and installer output
directories. Run `npm run build` without it if you want the default paths
shown above.

## Identifier and upgrade compatibility

The Tauri application identifier remains `game.sbs.space` for compatibility
with previously installed test builds. The visible product, launcher and
package name are now **SpaceNova**, version `0.3.1`. Existing installed
launcher builds do not update automatically.

## Build the Windows x64 installer (without owning a Windows machine)

The dedicated GitHub Actions workflow at
`.github/workflows/spacenova-windows.yml` builds an NSIS
`SpaceNova_*_x64-setup.exe` on a hosted Windows runner.
The Linux workflow and its `.deb` / `.AppImage` outputs remain unchanged.

1. Push changes to the existing `story_line` branch, or manually run the
   **Build SpaceNova Windows installer** workflow from the GitHub Actions tab.
2. Wait for **Test launcher** and **Build Windows NSIS installer** to pass.
3. Download the `spacenova-windows-x86_64` artifact from the workflow run.
4. Extract the artifact zip and share the resulting setup EXE with your Windows
   tester. The EXE installs the webview launcher; it does not install the game
   server or PostgreSQL.

Windows uses Microsoft Edge WebView2. The NSIS installer defaults to per-user
installation. It can install WebView2 if absent, subject to connectivity.
Keep the Tauri `identifier` stable so later releases can update the same app.

**First-install trust:** The test NSIS installer is currently unsigned with a
Windows Authenticode certificate, so SmartScreen may warn or an organization
policy may block installation. Do not ask users to disable security protections.
For public distribution, obtain an appropriate Windows code-signing
certificate. This is **separate** from Tauri updater artifact signatures.

### Native updater support in 0.3.0

The public key in `tauri.conf.json` is the public key generated by the Space
Nova operator; no private signing materials belong in this repository. From
version 0.3.1, Windows launches check the latest GitHub Release manifest
(`latest.json`) at startup and offer an explicit **OK / Cancel** confirmation
before installing a signed update. The native Rust process owns this flow and
only accepts Tauri-signed artifacts. There is **no Tauri IPC updater permission**
for the embedded game website.

The update check is best-effort and times out quickly. A restrictive network
blocking GitHub does not block startup or gameplay. The local/SSH route to
Phoenix is unaffected.

For Linux, **AppImages** can participate in native updates. `.deb` packages
remain updated through `apt` or manual package installation. For Windows,
Tauri's updater invokes the NSIS installer and exits the old app. Keep the Tauri
identifier unchanged for upgrade compatibility.

Existing 0.2.0 clients have no updater built in: install version 0.3.1
manually **once**. After a later, newer signed release is published, 0.3.0 can
offer to install it. Updating the Phoenix website/game does **not** require
a new native launcher build.

### Publishing an authenticated desktop update

**Do not share your private signing key or password with anyone.** Configure
these GitHub Actions repository secrets privately in Settings → Secrets and
variables → Actions:

- `TAURI_SIGNING_PRIVATE_KEY`: exact private key contents from
  `~/.tauri/spacenova.key` (not the public key)
- `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`: the passphrase chosen when generating
  the signing key

GitHub's public Actions jobs still produce ordinary unsigned **test**
installers with `npm run build`. Only the separate,
operator-triggered **Publish signed SpaceNova desktop release** workflow
receives the signing secrets and enables the optional
`src-tauri/tauri.updater.conf.json` build overlay.

To publish a version:

1. Confirm both normal Linux and Windows jobs are green on `story_line`.
2. Bump `version` together in `tauri.conf.json`, `Cargo.toml` and
   `package.json`. Change the verification test if needed.
3. In GitHub Actions, run **Publish signed SpaceNova desktop release**
   on branch `story_line` and enter the matching version (for example `0.3.0`).
4. The workflow signs Windows NSIS `.exe` and Linux `.AppImage`
   independently, generates a single manifest with the literal `.sig` contents,
   then atomically publishes the bundles, signatures and `latest.json` to
   the `vX.Y.Z` GitHub Release. An incomplete build cannot publish a manifest.
5. Test an **actual update** from 0.3.0 to a future 0.3.1 before advertising
   native automatic upgrades. Publishing 0.3.0 alone does not prompt 0.3.0
   clients to install anything.

**Security boundaries:** Updates are accepted only over HTTPS and verified
against the embedded signing public key. No privileged Tauri operations are
available to server-hosted web pages. This signing system is separate from
Windows Authenticode certificates (needed for trusted Windows publisher
reputation) and separate from the TLS configuration on the EC2 game server.

The workflow is manual; merely adding your GitHub Secrets will not
automatically publish any update.

## SpaceNova HUD design pass (0.3.1)

The Tauri launcher now uses a full-window flight-deck treatment rather than
an isolated centered web card. The Phoenix game, registration, login, and
Solar Atlas use the same dark/cyan UI language. All real input state, session
handling and server authority remain unchanged. This is a visual milestone,
not local asset bundling or an offline mode. See `docs/spacenova-ui.md`.

## Unified server and client releases

The public release version now comes exclusively from the umbrella root `mix.exs`. For future versions, use `./scripts/spacenova version X.Y.Z` rather than editing Tauri, npm or Cargo version fields manually. The unified release workflow derives those mandatory internal version fields in its build workspaces, publishes version-free public asset names, and includes the Linux dedicated server alongside the signed desktop installers. See `docs/spacenova-release.md`. The original `./scripts/spacenova publish` command remains as an alias for `release`.

## Installed production client through an SSH tunnel

The bundled launcher is the authority for the client proxy. Choose
Network settings → Manual SOCKS5 proxy, set host and port (for example
127.0.0.1:1080), then Save and restart client. Select System network settings
to remove the manual proxy. No environment-variable launch override exists.

A SOCKS5 proxy must already be running; the game does not create SSH tunnels.
The optional developer helper `./scripts/spacenova-tunnel` verifies or starts
the configured tunnel, independently of the game process. Keep its terminal
open if it created a tunnel. Launch the client normally from Applications.
Use System networking for direct local development where appropriate.
TLS certificate validation remains enabled.

## Native asset staging and local render check (migration milestone 1)

The desktop build now stages the existing renderer modules from
`apps/spacenova_web/assets/js/game`, the version-locked Three.js ES modules,
and game image assets under `clients/tauri/dist/ui`. This generated tree is
ignored by Git and bundled into the installer. It does not use a CDN.

Install locked Three.js dependencies before running the Tauri build or dev client:

```sh
cd ~/SpaceNova
npm ci --prefix apps/spacenova_web/assets
cd clients/tauri
npm ci
npm test
npm run build
```

The launcher now exposes **Test locally bundled Atlas / 3D / SBS graphics**.
That self-contained visual smoke check works without EC2 or login and uses
our real Solar Atlas and Three.js cockpit renderer against **synthetic fixture
state**. It does not simulate gameplay or send commands to the server.

**Migration limitation:** The playable `/play` page, its Phoenix-generated
markup, bundled CSS, and authenticated socket bootstrap still come from EC2.
The local render check does not replace that route yet. We retain it until an
authenticated native protocol/asset version boundary can be introduced safely.
No change to the SSH SOCKS5 tunnel or TLS validation is required.

## Native networking preferences (migration milestone 2)

The bundled launcher now has a **Network settings** control. Select either
**System network settings** or **Manual SOCKS5 proxy** (hostname and TCP port).
The native Rust app validates the values, saves them to the per-user Tauri
application config directory as non-secret `network.json`, and restarts the
client to apply the choice to its WebKitGTK/WebView2 webview.

This does **not** create an SSH tunnel, modify GNOME settings, store SSH keys,
or disable TLS validation. Keep the existing `tunnel()` function or
`scripts/spacenova-tunnel` running when selecting localhost port 1080.
The saved profile is authoritative. Invalid saved preferences fall back to
system networking and can be repaired from the launcher. Account creation,
password recovery and the website open in an isolated same-origin window
without native IPC permissions, leaving the bundled launcher available.

Only locally bundled main-window pages can call native networking commands.
Permission generation explicitly enumerates them in `build.rs` and the
local-only capability excludes remote origins; Rust independently rejects
commands from nonlocal webview URLs. The Phoenix /play page cannot manage
the user's OS or native settings.

To test this feature on Pop!_OS, first launch the installed client normally,
select Network settings → Manual SOCKS5, enter `127.0.0.1` and `1080`,
and choose **Save and restart client**. Keep the tunnel alive and then
launch the game. This is client-local and does not require deploying EC2.

## Standalone native gameplay (story_line)

**Launch standalone game** now opens a *local* `game.html`, not the remote
`/play` page. The built desktop package contains the same Solar Atlas and
3D/SBS cockpit template, Phoenix Channels JavaScript, Three.js, Tailwind
styles, image assets, and HUD modules as the server-hosted implementation.

The local login panel POSTs credentials (never saved) to
`/api/native/login` over HTTPS, receives a short-lived signed socket token,
then joins the authoritative Phoenix `world:*` Channel. Pilot commands,
collision, inventory, faction and combat authority remain server-side.
The native client refreshes its signed token every ten minutes and invalidates
the session on sign-out. Authentication requests have strict native-origin
CORS and a username-scoped attempt limiter; Phoenix Socket Origin verification
is still enabled. No TLS validation is disabled.

**Build dependencies:** in addition to Node/Rust/WebKitGTK, the native
build needs Elixir/Erlang and the project's Mix deps. The npm prebuild hook
compiles the local game bundle with `mix esbuild spacenova_native` and
local stylesheet with `mix tailwind spacenova_web`; Tauri includes the
compiled files in the installer. The game template is statically converted
from the canonical Phoenix HEEx file, with explicit failure if new HEEx
expressions appear.

1. Deploy the matching EC2 release first (release manager option 9) to
   introduce the new native login/refresh/logout JSON API.
2. Build/install a matching story_line desktop package.
3. Keep the existing SSH SOCKS5 proxy active, configure Networking if needed,
   then select **Launch standalone game** and sign in with the verified pilot.

For now, pilot equipment modification is still provided by the Phoenix
website; native loadout editing will be migrated separately. The
native UI displays a reminder instead of navigating away from the local
renderer. The existing hosted `/play` page remains functional for browser
users and regression testing.

This is an *online* multiplayer client, not an offline single-player game:
only assets, rendering and input handling are local.

## Stage 1b — One QR, built into PILOT HMD

The **SBS relay test** launcher button, separate invitation input, and phone
clipboard/paste controls were removed. Run the Tauri client with
`bash clients/tauri/scripts/dev-sbs-relay.sh` and sign into the native game.
From **Atlas → PILOT HMD**, opening the unpaired headset panel now starts the
opt-in TLS listener and prepares a ten-minute challenge automatically.
The **same existing headset QR** embeds this challenge only in the browser
URL **fragment**, never a Phoenix query string. The phone redeems its normal
Phoenix QR pairing first, then attempts a trusted HTTPS connection to Tauri
and posts the one-time proof directly to the native LAN listener.

The desktop's PILOT HMD panel shows **LOCAL LINK / AWAITING PHONE**, then
**LOCAL LINK / VERIFIED**, with one compact **CHECK LINK** status button once
Phoenix reports the headset connected. No phone IP discovery, copied URL,
second QR, or separate launcher modal is involved. No game state or assets
travel over the relay yet; Phoenix remains the SBS source during this stage.

Only the **native compiled client** is authorized to start the listener.
A browser-served game continues using its existing Phoenix-only pairing flow.
If `SPACENOVA_SBS_BIND/CERT/KEY` are missing, or the chosen headset QR
origin differs from the trusted HTTPS `LAN-IP:4443` endpoint, the normal
Phoenix QR still works but the LAN proof cannot be verified. Do not bypass
Android certificate warnings. An already-paired phone can scan the small **reconnect QR** in the paired
section without forgetting or re-registering. It must still possess its
existing saved Phoenix headset credential. The new QR carries only the
temporary LAN challenge; there is no second Phoenix pairing code.

For LAN problems, verify the laptop's LAN IP matches the certificate SAN,
Android trusts the local HTTPS CA, and port 4455 is reachable. Never bypass
certificate warnings. Set `SPACENOVA_DEV_LAN_HOST=192.168.x.y` if the
developer script chooses the wrong network adapter.

### Native connection recovery

If the page is blank, use the native Connection recovery menu to restart or explicitly reset the manual proxy to system networking. On Linux the manual proxy excludes bundled and loopback hosts so the launcher can load independently. Test with a stopped proxy and an unreachable server before release.
