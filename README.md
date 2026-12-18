# SpaceNova

**Space exploration · Survival · Industry · Adventure**

SpaceNova is an online multiplayer space adventure set in a living Solar System, with a locally rendered desktop client and an authoritative Elixir/OTP game server. Explore in the Solar Atlas, pilot ships in a 3D cockpit, trade and outfit vessels, dock at stations, interact with NPCs, and progress through a developing campaign. Side-by-side (SBS) headset presentation and gamepad controls are part of the client architecture.

- Project: [bushman77/SpaceNova](https://github.com/bushman77/SpaceNova)
- Public site and game-server origin: [spacenova.info](https://spacenova.info)
- Companion world and asset authoring tool: [AI3D Studio](https://github.com/bushman77/ai3d)

## Development status — December 13, 2026

The source identity migration to SpaceNova is complete on `main`. The renamed umbrella and native client passed local regression testing (1,751 tests across JavaScript, Python, Elixir and Rust). This is a source milestone, not a new production release.

**The development launcher now has a native content patcher v1.** Play remains hidden until the selected server's explicitly staged content catalog and required assets verify. Public content is not yet deployed; see [local content playtest](assets/README.md#content-patcher-v1-supersedes-local-copy-readiness-above). Account management, network settings and the offline render diagnostic remain available.

The existing v0.4.0 production release is separate from this development state. No new release or VPS deployment resulted from the rename.

## Architecture

| Component | Responsibility |
| --- | --- |
| [Core](apps/core/README.md) | Pure game mechanics, catalogues, navigation, combat, NPC decisions and supervised authoritative world runtime |
| [SpaceNova](apps/spacenova/README.md) | PostgreSQL persistence, accounts, fleet, inventory, equipment, economy, quests and event integration |
| [SpaceNovaWeb](apps/spacenova_web/README.md) | Phoenix/Bandit endpoint, website and accounts, authenticated native API and multiplayer channels, shared renderer source |
| [Desktop client](clients/tauri/README.md) | Tauri 2/Rust, locally bundled JavaScript and Three.js, launcher, rendering, input, secure native bridges and signed application updates |
| [Compiled world assets](assets/README.md) | Revisioned EQG candidates, local verification and server collision commissioning |
| AI3D Studio | Separate authoring, generation and export project; future game-content publishing authority |

The client sends intentions; the server owns accepted multiplayer state, movement, combat outcomes, transactions and progression. Local camera prediction and compiled-zone movement make rendering responsive without giving the client authority over accepted world state.

The desktop game is not a streamed browser page and is not an offline single-player game. The website provides accounts, equipment management and downloads; the former hosted `/play` route redirects to the website. A secure phone browser provides the paired SBS headset experience.

See [architecture and implementation boundaries](docs/architecture.md), [story bible](docs/story/README.md) and [roadmap](ROADMAP.md).

## Game content direction

SpaceNova's planned direction is a connected planetary survival, exploration and industrial adventure. Read the [game design direction](docs/GAME_DIRECTION.md) and the [public vision page](https://spacenova.info/game-direction) (available after server deployment). Spacecraft construction remains the immediate priority. The planned mechanics below are not a claim of current playtest availability.

AI3D Studio authors and exports worlds. SpaceNova consumes compiled assets rather than rebuilding commissioned world geometry in the client. The first compiled zone is Continental Gateway on Earth. Its static EQG rendering and authoritative collision pipeline exist; only the commissioned central walking footprint is supported, not unrestricted whole-planet movement. Legacy procedural environments remain in the code where they have not yet been replaced.

Next, AI3D must prove publishing to a named Git LFS source, including immutable revisions, a catalog, checksums and independent retrieval verification. Only after that will SpaceNova gain real automatic content downloads and replace the progress bar with Play. GitHub Releases remain for signed application/server packages; content publication is a distinct planned workflow.

Git LFS publication remains unimplemented. The v1 launcher downloads from an explicitly configured Phoenix content root; no production deployment has occurred.

## Local development

Recommended tested development toolchain: Elixir 1.18.4 / Erlang OTP 27.3, PostgreSQL 16, Node.js 22 (CI), Python 3, Git, and stable Rust with the Tauri platform prerequisites. See [desktop prerequisites](clients/tauri/README.md).

Development and test configuration use local PostgreSQL databases `spacenova_dev` and `spacenova_test` with the checked-in development-only role/password. Configure your local database accordingly; never reuse those credentials in production. Desktop development needs no certificates. Headset SBS/VR additionally requires locally trusted HTTPS certificates; without them the headset listener on port 4443 is withheld with a message at boot and everything else runs normally. Follow [local HTTPS setup](docs/helmet-local-https.md) when you want the headset; never commit private keys.

From a clean checkout:

```bash
git clone https://github.com/bushman77/SpaceNova.git
cd SpaceNova
mix setup
npm ci --prefix clients/tauri
```

Start the local game server in a terminal:

```bash
SPACENOVA_LOOPBACK_ONLY=1 mix phx.server
```

The default desktop HTTP origin is `http://127.0.0.1:4000`. On a trusted LAN, the separate headset HTTPS listener uses port 4443; see the headset guide for certificate and LAN settings.

Start the desktop client in another terminal:

```bash
npm ci --prefix apps/spacenova_web/assets
npm run --prefix clients/tauri dev
```

Choose the local server in launcher connection settings. The launcher can be smoke-tested without a game-server connection; game entry requires the selected server's content catalog. Use the explicit local content staging workflow in assets/README.md. Development account emails can be inspected in the local `/dev/mailbox` when registration is enabled.

### Tests

```bash
./scripts/spacenova test
python3 -m unittest discover -s scripts -p 'test_spacenova_*.py'
MIX_ENV=test mix ecto.create
MIX_ENV=test mix ecto.migrate
MIX_ENV=test mix compile --warnings-as-errors
mix test
npm run --prefix clients/tauri predev
cargo test --manifest-path clients/tauri/src-tauri/Cargo.toml
```

Stage the native frontend before Cargo tests because Tauri embeds `clients/tauri/dist/ui`. Run `mix precommit` for the additional formatting and dependency checks. Review dependency security advisories before releasing.

## Building, releases and hosting

Run `./scripts/spacenova` for the build manager. It supports local Linux installers, GitHub Actions Windows builds, status/download, version preparation and explicit release/deployment operations. The umbrella `mix.exs` version is authoritative; native package metadata is generated by the build manager. Do not infer the current public release from unsynchronized native build metadata.

The established hosting topology is an OVHcloud Ubuntu VPS, with Caddy HTTPS at `spacenova.info:443` forwarding to Phoenix on loopback port 4000. PostgreSQL stores persistent player state. Production uses privately managed `DATABASE_URL`, `SECRET_KEY_BASE` and service configuration. Never commit production secrets, signing keys or TLS keys.

See the [release runbook](docs/spacenova-release.md), [networking guide](docs/spacenova-port-4000.md), and [migration compatibility notes](docs/RENAME_MIGRATION.md). Publishing signed installers and deploying the server are separate operations. Neither is part of this documentation update. The next production release still requires dependency remediation, content distribution and upgrade verification.

## Further reading

- [Client development, controls and packaging](clients/tauri/README.md)
- [Compiled-zone and content pipeline](assets/README.md)
- [Campaign and planetary design](docs/story/README.md)
- [Change history](CHANGELOG.md) and [roadmap](ROADMAP.md)

Detailed early experiments and milestone-by-milestone implementation notes remain in the [previous README snapshot](https://github.com/bushman77/SpaceNova/blob/45a84a93f530de2b6606a23468ed12ec84870618/README.md). Historical instructions are not current setup requirements.
