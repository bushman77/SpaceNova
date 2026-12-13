# SpaceNova — unified GitHub release runbook

All release changes land on the existing **main** branch. No temporary branch
and no automatic server deployment are required. The release manager runs on
Linux; Windows compilation runs in GitHub Actions on Windows.

## Versioning

The single authoritative public release version is the umbrella root
`mix.exs` project's `version:` field, initially aligned to `0.3.1`
to preserve the currently installed Tauri client's upgrade ordering.

Use `./scripts/spacenova version X.Y.Z` to change **only** `mix.exs`.
The release workflow calls `python3 scripts/spacenova-version.py sync`
in isolated Windows/Linux runner checkouts to derive the mandatory Tauri,
Cargo, npm package, and npm lockfile build versions. Those files are build
metadata, not additional independent release versions. The helper also has
offline Python regression tests.

**Release asset filenames deliberately contain no version suffix.** The
GitHub tag, e.g. `v0.3.1`, identifies the revision. OS installation
metadata and signed update manifests still carry a real semantic version.

Artifacts in every versioned GitHub Release:

- `spacenova-server-linux-x64.tar.gz` — Ubuntu 24.04 x86_64 OTP release
- `spacenova-linux-x64.AppImage` and `.AppImage.sig`
- `spacenova-linux-x64.deb`
- `spacenova-windows-x64-setup.exe` and `.exe.sig`
- `latest.json` — Tauri signed-updater manifest
- `SHA256SUMS` — checksums for all other release assets

The Android SBS headset remains a Phoenix-served secure browser experience,
available at `/helmet`; there is no APK in this milestone.

## Publish a release from Pop!_OS

Prerequisites: Git, GitHub CLI (`gh auth login`), a clean `main` checkout
synchronized to `origin/main`, and the existing Tauri signing credentials
stored as **GitHub Actions repository secrets**:

- `TAURI_SIGNING_PRIVATE_KEY`
- `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`

Never paste these into a shell command, release description, chat message, or
repository file. The private signing key does not belong in source control.

The interactive menu is `./scripts/spacenova`. For a new version:

```sh
cd ~/SpaceNova
./scripts/spacenova version 0.3.2
git diff -- mix.exs
git add mix.exs
git commit -m "Release SpaceNova v0.3.2"
git push origin main
./scripts/spacenova release 0.3.2
./scripts/spacenova status
```

The release command asks you to type `PUBLISH`. It dispatches
`.github/workflows/spacenova-release.yml` with the exact branch commit
SHA. It refuses an unsynchronized checkout, unmatched version, existing tag,
or existing GitHub release.

GitHub Actions tests the entire Elixir umbrella, browser JavaScript, and
Tauri launcher. It then builds the server, Windows and Linux installers,
validates signatures and artifacts, and verifies SHA-256 sums. All jobs must
succeed before the publisher creates a **draft** release with all assets and
then publishes it. A failed build cannot publish a new public release.

The publish action never restarts or deploys to a VPS.

## Dedicated server

The local **option 8 / `./scripts/spacenova server`** is diagnostic.
It builds an isolated copy from `git archive HEAD` under a temporary
directory, excluding ignored/untracked local development certificates and
workstation files. It neither deletes nor moves your TLS keys. Build tools
and dependencies are fetched into the temporary copy, which is removed
when the command finishes. Its output is
`dist/releases/spacenova-server-linux-x64.tar.gz`. Sufficient free disk
space and a working production Mix/npm toolchain are required. Local
builds are not guaranteed to be ABI-compatible with Ubuntu 24.04; use
the GitHub Actions package for server deployment.


The server build uses OTP/Elixir on Ubuntu 24.04 x86_64, builds/digests
production Phoenix assets, creates `mix release space_mmo`, and validates
the release archive. A release-only entrypoint is provided for migrations:

```sh
space_mmo/bin/space_mmo eval 'SpaceNova.Release.migrate()'
```

The CI server job exercises database migration and HTTPS startup against
a disposable PostgreSQL service with ephemeral TLS credentials. Production
certificates, `DATABASE_URL`, `SECRET_KEY_BASE`, and email credentials
are **not** distributed in the server archive.

Production deployment is a separate, deliberate operation after backups,
migration review and compatibility checks. Running this GitHub publishing
workflow alone does not deploy the server.

## First-time VPS setup and option 9 — deploy the server

Use a fresh Ubuntu 24.04 x86_64 VPS with the ubuntu SSH account and
passwordless sudo. Verify the host fingerprint and install a dedicated
public key from your workstation before running any automation.

Create a trusted, local shell configuration (not committed to Git):

```sh
mkdir -p ~/.config/spacenova
chmod 700 ~/.config/spacenova
vim ~/.config/spacenova/deployment.conf
```

```sh
SPACENOVA_DEPLOY_HOST=ubuntu@your-vps-address
SPACENOVA_DEPLOY_SSH_KEY="$HOME/.ssh/spacenova_ovh"
```

Set the configuration file mode to 600. Environment variables override it;
no default remote address or key is used. If your private key is encrypted,
load it into ssh-agent before running these noninteractive SSH commands.

```sh
cd ~/SpaceNova
git switch main
git pull --ff-only origin main
./scripts/spacenova bootstrap
```

Bootstrap asks for BOOTSTRAP confirmation, installs PostgreSQL 16 and
Caddy, creates the database and root-only environment file if absent,
and installs the systemd unit. It does not start the game, change existing
credentials, overwrite conflicting Caddy/systemd files, modify DNS, or
enable a firewall. Partial database setup is refused on retry if the
role/database exists but the environment file is missing; inspect manually.
Email and public registration are disabled until a real mail transport is configured.

Before enabling UFW, verify the actual SSH port and any provider firewall
rules. On a fresh server using port 22, the intended rules are:

```sh
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw status verbose
# Enable only after verifying SSH access and the above rules.
sudo ufw enable
```

Do not expose PostgreSQL or Phoenix port 4000. Update the DNS A record for
spacenova.info and www.spacenova.info to the new server (review any AAAA records), then verify
Caddy HTTPS once the game is deployed. If global terrain packs are needed,
provision and configure SPACENOVA_TERRAIN_PACK_DIR separately.

After publishing a signed GitHub release, deploy that exact server archive:

```sh
./scripts/spacenova deploy v0.3.10
```

Without a tag, option 9 deploys a verified Ubuntu build for the exact
origin/main commit from spacenova-server-build.yml. The tag form downloads
the published server archive and the server's checksum from SHA256SUMS.
Both forms verify the archive before SSH and again on the VPS, and require
explicit DEPLOY confirmation. First-time install and updates share the
same migration and health checks. Back up existing player data before upgrades.

The remote update uses only a *temporary* folder inside
`/home/ubuntu/deploy`. For upgrades it stops `space-mmo` and moves the existing OTP release
aside (no copy); for first installs it installs directly. Both use the same
`/home/ubuntu/deploy/space_mmo` location, runs `SpaceNova.Release.migrate()`,
restarts systemd and checks the local Phoenix login endpoint. On failure it
tries to restore the prior executable and start the previous service. On
success it removes the temporary folder and the previous executable. It
does **not** modify the external PostgreSQL database contents other than
running declared schema migrations, the private environment file, or Caddy.
There are no permanent backup directories.

**Caution:** Deployment causes a brief outage. Automatic executable rollback
cannot undo a database migration. This option is for the current development
deployment; back up important production player data before using it in a
non-disposable environment. If SSH disconnects during the swap or rollback
fails, inspect the remote staging folder and `systemctl status space-mmo`
before retrying. The SSH key must already be authorized and `sudo -n
systemctl` must work for `ubuntu`.

## SpaceNova public-domain cutover (OVHcloud)

The new canonical origin is `https://spacenova.info`. DNS delegation and public certificates are pending as of 2026-12-07. Keep the existing running release and `PHX_HOST` unchanged until both public names resolve to the VPS and Caddy presents trusted certificates. Then back up the private environment file, set `PHX_HOST=spacenova.info`, restart `space-mmo`, and verify login, registration email URLs, native authentication and WebSocket connections. Keep the old Caddy hostname during transition; after verification, redirect legacy browser traffic to the canonical origin (old native clients may require manual server selection). Do not publish the new desktop default before the new endpoint is ready. Saved former public origins migrate on launcher start; custom and local origins are preserved. Remembered credentials remain scoped to the original origin, so pilots may need to sign in again. GitHub updater endpoints and signing keys are unchanged.

## Desktop and updates

Windows uses signed NSIS updater bundles. Linux AppImage supports signed
Tauri updates; the Debian `.deb` installer is updated manually or through
package management. Update signatures remain valid when installers are
copied to stable public filenames. `latest.json` links to the corresponding
assets under the specific release tag, while installed clients check GitHub
Releases' `latest` endpoint.

The existing Tauri identifier `game.sbs.space` is retained. Server-hosted
game UI and SBS headset pages can update with the Phoenix deployment, without
shipping a new native desktop binary.

GitHub release signatures and Windows Authenticode publisher certificates
are separate concerns. An unsigned-in-Authenticode Windows installer may
still prompt Windows SmartScreen.

## Troubleshooting and known limitations

- The usual `mix precommit` alias has pre-existing repository-wide
  formatting drift; the release pipeline runs compilation and full tests
  independently without rewriting unrelated files.
- The official server archive is built on Ubuntu 24.04; running a locally
  built archive on a different Linux distribution is not a supported
  compatibility guarantee.
- CI signing requires properly provisioned GitHub Actions secrets.
- Native Windows/Linux installer behavior and headset pairing still need
  manual smoke testing on representative devices.
- Re-running a release for an existing tag is intentionally rejected.
- If the final publish step fails after creating a draft, inspect and
  manually resolve that draft; do not overwrite a tag or force-push it.

## Historical AWS Caddy deployment — 2026-11-06 correction

Production TLS is already terminating in Caddy on standard 443 for
`https://spacenova.info`. Caddy proxies to Phoenix HTTP on
`127.0.0.1:4000`. The old documentation incorrectly expected Phoenix
to manage its own certificate on EC2.

Before replacing the running server:

1. Rebuild the **server** archive after pulling the Caddy proxy mode commit:
   `./scripts/spacenova server`. An archive built before this correction
   does not support `SPACENOVA_PROXY_MODE=true`.
2. Upload and stage the rebuilt archive. Keep the existing running
   service intact until the database backup and new runtime configuration
   have been verified.
3. Add `SPACENOVA_PROXY_MODE=true` to the existing private
   `/home/ubuntu/.config/space_mmo.env`. Keep its existing database
   and session secrets untouched.
4. Preserve the previous release directory; perform a controlled service
   stop, binary swap, database migration and systemd restart. Verify
   localhost HTTP on 4000 and public Caddy HTTPS on 443.
5. Deploy the new Tauri client in a separately versioned future release.
   The new launcher defaults to port 443 and migrates saved
   `https://spacenova.info:4000` URLs. Old signed clients do not
   receive this change until rebuilt/upgraded.

Both configurations remain supported: Caddy proxy mode must be
explicitly enabled; direct Phoenix TLS still requires its own PEM files.

See `docs/spacenova-port-4000.md` for listener/security details.
