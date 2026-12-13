# SpaceNova desktop client

Tauri 2 / Rust desktop launcher with a locally bundled JavaScript and Three.js game renderer. Supported build targets are Linux x86-64 (`.deb`, AppImage) and Windows x86-64 (NSIS installer). Multiplayer simulation, transactions and persistence run on the remote or local Phoenix game server, not inside the desktop executable.

## Current launcher

The default server is `https://spacenova.info`. The launcher has connection settings, account creation/recovery, application update checking and an offline render diagnostic.

During the pre-publication milestone, **Game content stays at 0%**, with a waiting-for-published-assets message in place of Play. No publishing source or real catalog downloader is configured. Manual EQG import has been removed, and direct game-page activation is also gated. A previously installed archive cannot satisfy the published-content gate. This is intended behavior, not a network or launch failure.

When the future publishing pipeline is implemented, the launcher will resolve and verify the required content, display actual transfer progress and expose Play only when ready. Application updates and game-content updates are separate mechanisms.

## Local runtime and server boundary

- `ui/` contains bundled launcher, native login/bootstrap, network preferences, and preview UI.
- `scripts/build-native-assets.mjs` builds the shared native game and helmet gateway JavaScript/CSS through Mix.
- `scripts/stage-client.mjs` stages local modules, graphics, Three.js vendor dependencies and generated game HTML into `dist/ui`.
- `src-tauri/` contains native Rust commands, restricted capabilities, networking, remembered-login vault integration, gamepad polling, SBS LAN support, local world verification and signed application updates.

The desktop uses native authentication JSON endpoints under `/api/native` and authenticated Phoenix channels. Remote account pages are separate from the local game and do not receive native capabilities. Remembered native credentials use the OS credential store, not plaintext web storage. The local EQG reader requires the exact revision digest; there is no remote archive fallback in the current renderer.

## Developer setup (Pop!_OS / Ubuntu)

Install Git, Node.js/npm, stable Rust, Python 3, the Elixir/OTP and PostgreSQL toolchain described in the [root README](../../README.md), and Tauri Linux dependencies:

```bash
sudo apt update
sudo apt install -y libwebkit2gtk-4.1-dev build-essential curl wget file \
  libxdo-dev libudev-dev pkg-config libssl-dev libayatana-appindicator3-dev librsvg2-dev
```

Configure development TLS as described in [local headset HTTPS](../../docs/helmet-local-https.md). The dev Mix configuration requires those ignored certificate files before building native assets. Reuse trusted certificates only when their SAN matches the current LAN address.

From the repository root:

```bash
npm ci --prefix apps/spacenova_web/assets
npm ci --prefix clients/tauri
npm run --prefix clients/tauri dev
```

The `predev` npm hook generates and stages the frontend automatically; Tauri then starts without a separate web development server. To test against a local Phoenix instance, run `mix setup` and `SPACENOVA_LOOPBACK_ONLY=1 mix phx.server` in a separate terminal, then select **Use local server / port 4000** in connection settings. The current content gate still prevents gameplay entry.

### Regression tests

```bash
./scripts/spacenova test
npm run --prefix clients/tauri predev
cargo test --manifest-path clients/tauri/src-tauri/Cargo.toml
```

If Cargo reports that `../dist/ui` does not exist, run the frontend preparation command first. Generated frontend files are not source files.

### Connection settings

Remote servers require HTTPS (port 443 or explicit 4000); development HTTP is restricted to loopback port 4000. Enter an origin without paths, credentials, query strings or fragments. The selected origin and optional manual SOCKS5 proxy are saved locally. The proxy is opt-in, and changing it requires restarting the client. The settings do not start SSH tunnels or change system networking. Use **Connection recovery** in the native menu to reset a bad proxy configuration. Do not disable TLS verification.

## Gameplay and headset architecture

The renderer provides Solar Atlas, local 3D and side-by-side cockpit presentation, HUD, NPC dialogue and gamepad support. Existing game input includes W/S pitch, A/D yaw, Q/E roll, =/- throttle, right mouse laser fire, M Atlas and V to switch the two cockpit presentations. R3 fires in flight or interacts on foot; the walking stick layout is configurable, and controller dialogue selection is supported. These are implemented controls, not an indication that Play is enabled during this milestone.

The phone SBS viewer uses secure pairing and a read-only visual projection, with local LAN relay/gateway support where available and Phoenix paths retained. No separate Android APK is required. See [pilot HMD](../../docs/pilot-hmd.md), [local HTTPS](../../docs/helmet-local-https.md) and [relay documentation](../../docs/sbs-local-relay-bandwidth.md) for detailed implementation notes. Live gameplay, phone pairing and compiled-zone parity must be verified after content distribution is ready.

## Installers and application updates

From the repository root, use the build manager:

```bash
./scripts/spacenova
./scripts/spacenova test
./scripts/spacenova linux
./scripts/spacenova windows
./scripts/spacenova status
./scripts/spacenova download
```

Linux builds produce diagnostic installers under `dist/releases/`. Windows builds use GitHub Actions on Windows; GitHub operations require an authenticated `gh` CLI. Build/release commands may require a clean, synchronized main checkout. See [release runbook](../../docs/spacenova-release.md) for signed release procedures; do not publish a new build while the pre-publication gate and security/upgrade requirements remain unresolved.

The version authority is the root Mix project, synchronized into Tauri/npm/Cargo build metadata during packaging. The stable native identifier is `game.sbs.space`. Preserve the signing key and identifier for installed data, credentials and update verification. Updater metadata targets the renamed repository's `releases/latest/download/latest.json`; a successful app update does not establish readiness of separately distributed world content. Linux and Windows upgrade testing remains outstanding.

[World asset pipeline](../../assets/README.md) · [Migration compatibility](../../docs/RENAME_MIGRATION.md) · [Previous detailed client milestones](https://github.com/bushman77/SpaceNova/blob/45a84a93f530de2b6606a23468ed12ec84870618/clients/tauri/README.md)
