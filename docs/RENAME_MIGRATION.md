# SpaceNova identity migration

The goal is one canonical name: **SpaceNova**. Use `SpaceNova` / `SpaceNovaWeb` for Elixir modules, `spacenova` / `spacenova_web` for OTP applications and paths, `SPACENOVA_*` for new environment variables, and `spacenova-*` for build artifacts and CLI tooling.

This is an isolated source migration. Do not publish, deploy, or bootstrap an existing server from the migration branch.

## Worktree and audit

From the existing clean or dirty local checkout (the original working tree is not modified):

```bash
cd ~/SpaceNova
git fetch origin
git worktree add --track -b bushman77/spacenova-rename \
  "$HOME/SpaceNova-rename" origin/bushman77/spacenova-rename
cd ~/SpaceNova-rename
python3 scripts/rename-project.py
```

The migration enumerates tracked files, checks destination collisions, proposes case-aware changes to text and paths, and prints storage/protocol/identity-related lines for review. Generated geometry payloads and binary art stay byte-identical. It does not rename repository settings, rewrite history, or touch ignored assets/certificates in the original checkout. The migration tool and these notes themselves intentionally refer to the historical identity.

After reviewing the report, use `python3 scripts/rename-project.py --apply` to stage the mechanical migration. Inspect `git diff --cached --stat` and `git diff --cached`. Review the remaining old-name references, particularly persistent keys and historic asset links, before committing. This is a starting point for compatibility testing, not a certification that every identifier can be renamed safely.

## Compatibility gates

- **Production database:** retain the deployed `DATABASE_URL`, existing PostgreSQL role/database, schema migration versions, and all player progress. Renamed app/module names must work with that same database; changing physical production DB names needs a separate backup and migration. The neutral `space_mmo` release and `space-mmo` service remain unchanged.
- **Development and tests:** the mechanical rename changes default development/test database names. Create disposable test databases as required. Plan migration of existing development data separately; do not drop or overwrite the old database.
- **Production configuration:** runtime/dev Elixir config prefers new `SPACENOVA_*` variables and falls back to previously used `SUNRACER_*` variables for matching single-argument lookups. Review all remaining shell and environment references. Before the new CLI deploys, migrate the trusted local deployment configuration to `~/.config/spacenova/deployment.conf` and use `SPACENOVA_DEPLOY_HOST` / `SPACENOVA_DEPLOY_SSH_KEY`. Keep the same private key file. Do not run bootstrap on the existing VPS.
- **Client identity:** preserve Tauri's existing `game.sbs.space` identifier and signing key; keep the legacy cookie key and former public-origin migration. Check saved browser-storage keys and native remembered-login behavior. The new product name and binary/package filenames require a tested upgrade path from the old package, rather than assuming automatic replacement.
- **Published releases:** existing tags and assets are historical; do not change or delete them. New packages will use new names. Test update discovery and signature verification after renaming repository settings.
- **Assets:** keep original EQG and collision data intact. The isolated worktree will not include ignored compiled files or private TLS keys; do not add those to Git.

## Verification before merging

Run the renamed CLI's test command, Python suites, Elixir compilation and tests, and the Rust tests. Verify the renamed application starts and uses a disposable database. Exercise browser/native authentication, saved state, headset mode, compiled-world entry and controller support. Confirm the packaging workflow produces the new artifact names. Run a Linux and a Windows installer upgrade test. Review the source and explicitly resolve remaining old-name uses. No production release should be issued until these gates pass.

The repository settings rename itself is separate from code commits. Once the source is validated, rename the GitHub repository to `SpaceNova` in its settings or with an authenticated administrator's GitHub CLI, then update local remotes and verify CI/updater URLs. Preserve repository history, releases, and signing secrets. Do not rename an external repository or publish any assets as part of this migration.

AI3D publishing-source integration is out of scope for this branch.
