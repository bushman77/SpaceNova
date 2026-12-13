# SpaceNova identity migration

Canonical naming: `SpaceNova` / `SpaceNovaWeb` for Elixir modules, `spacenova` / `spacenova_web` for OTP applications and paths, `SPACENOVA_*` for environment variables, and `spacenova-*` for build artifacts and CLI tooling.

## Status — 2026-12-13

The mechanical rename was committed on `bushman77/spacenova-rename`. The owner reported 805 gameplay JS, 85 desktop JS, 80 Python, 756 Elixir and 25 Rust tests passing (1,751 total) before the pre-publication launcher change. The launcher waiting state was subsequently verified by screenshot: 0%, no Play button, no manual EQG picker. The final branch must be retested after the launcher and compatibility changes. The temporary rename utility is removed; its historical commits remain available. The vegetation attribution now uses SpaceNova; its encoded land-cover payload and stored SHA-256 were unchanged.

## Intentional historical references

The following old-name references are compatibility contracts, not current project branding:

- `apps/spacenova_web/lib/spacenova_web/endpoint.ex`: the existing signed session cookie `_sunracer_web_key`.
- `apps/spacenova_web/lib/spacenova_web/game_auth.ex` and `apps/spacenova_web/test/spacenova_web/controllers/session_controller_test.exs`: existing remembered-browser cookie `_sunracer_remember`, so sign-out and sign-in continue to manage the same cookie; negative branding assertions deliberately reject the former brand.
- `clients/tauri/ui/server_url.mjs` and `clients/tauri/tests/server_url.test.mjs`: old `sunracer.ddns.net` origins migrate to the current public origin.
- `config/dev.exs` and `config/runtime.exs`: `SUNRACER_*` fallbacks for old private environment files; new configuration uses `SPACENOVA_*`.

Check remaining references with `git grep -ilE 'sun[-_ ]?racer'`; this document is also expected to match. No credentials, server configuration files, historical tags or binary assets need to be rewritten. Removing the compatibility contracts entirely requires an explicit migration of deployed configuration and existing client/browser state.

## Verify before merging

From the existing isolated rename worktree, run:

```bash
./scripts/spacenova test &&
python3 -m unittest discover -s scripts -p 'test_spacenova_*.py' &&
MIX_ENV=test mix ecto.create &&
MIX_ENV=test mix ecto.migrate &&
MIX_ENV=test mix compile --warnings-as-errors &&
mix test &&
npm run --prefix clients/tauri predev &&
cargo test --manifest-path clients/tauri/src-tauri/Cargo.toml
```

The dev worktree requires its own ignored local TLS certificates; never commit keys. Review any Cargo.lock changes before committing them. Retain the original working tree, branches, and stashes.

## Repository cutover

After the final tests pass, rename the repository in GitHub Settings to `SpaceNova` (requires an administrator), update the local origin, verify the renamed repository and CI, then merge the validated rename branch into main without rewriting history. The new CLI and updater URLs already target `bushman77/SpaceNova`. The rename itself does not publish or deploy a release.

## Production release gates (separate from the source rename)

- Keep deployed `DATABASE_URL`, PostgreSQL role/database, schema migration versions and player progress intact. The neutral `space_mmo` OTP release and `space-mmo` systemd service remain unchanged. Physical database renaming requires a separate backup/migration.
- Migrate the trusted local deployment configuration to `~/.config/spacenova/deployment.conf` with `SPACENOVA_DEPLOY_HOST` and `SPACENOVA_DEPLOY_SSH_KEY`, retaining the same private key. Do not bootstrap the existing VPS. Verify runtime environment compatibility.
- Keep Tauri's `game.sbs.space` identifier and signing key. Check browser-storage preference migration, remembered native credentials, update discovery, Linux/Windows package upgrade compatibility and signing. A changed product/package name does not guarantee a seamless upgrade.
- Preserve historical tags/releases and existing compiled world payloads; do not add private keys or ignored assets to Git.
- Resolve reported dependency security advisories before publishing/deploying the next production release. Game entry, authenticated gameplay, controller, headset, and published-content verification must be exercised once content distribution exists.

The pre-publication launcher deliberately cannot launch the game. AI3D, Git LFS source configuration, publishing, and real downloads remain out of scope until the source identity migration is complete.
