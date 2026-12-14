# Spacecraft asset verification (OPT-006C, consuming side)

Status: **implemented and covered by automated tests; no in-game verification
has been performed.** Elixir was unavailable in the environment that produced
this change, so `mix precommit` was not run. No asset is registered in
`SHIP_MODEL_ASSETS`, so no visual is enabled by this change and the procedural
hull remains what every pilot sees until an owner registers one.

## What this closes

AI3D records what it installed. SpaceNova now checks it.

`ai3d install-ship` binds an install to the artifact Studio validated: it
enforces the runtime manifest when one is present, refuses a preview whose
SHA-256 does not match the recorded `glb_sha256`, blocks on confirmed spatial
interference and on an unsatisfied strict runtime budget, and writes each
installed asset's identity to `.ai3d-install.json` beside the GLB. AI3D
`8d8c956` and `ai3d/docs/RUNTIME_MANIFEST.md` both recorded the one remaining
gap: the game did not read that receipt before loading the asset.

Before this change `installShipVisual` resolved a path from the frozen allowlist
and handed the URL to `GLTFLoader.loadAsync`. The renderer displayed whatever
bytes were at that path. A truncated copy, an asset from an older design, a
hand-dropped file or a reinstall that had not completed were all indistinguishable
from the validated artifact.

## The contract

The receipt describes a directory, so both paths derive from the one the
allowlist resolved — nothing assumes a fixed asset directory:

```text
/images/game/ship/spacenova.glb  →  /images/game/ship/.ai3d-install.json
```

An asset is displayed only when all of the following hold:

| Check | Refusal reason |
|---|---|
| The model ID is a known fit | not a ship model; no request is made |
| The ID is registered in `SHIP_MODEL_ASSETS` | not registered; no request is made |
| A receipt exists, parses, and carries schema `ai3d.install_receipt.v1` | no readable install receipt beside the asset |
| The receipt has an entry for this filename, as an own property | no entry for the file |
| `runtime_id` equals the model ID being installed | receipt records a different runtime ID |
| `bytes` equals the fetched byte length | byte length mismatch |
| `sha256` is 64 lowercase hex characters | no recorded digest |
| SHA-256 of the fetched bytes equals `sha256` | does not match its recorded SHA-256 |
| The entity still exists | abandoned; nothing is parsed |

Every refusal keeps the procedural hull, says why on the console, and parses
nothing. A refusal is an ordinary outcome, not an error: the fallback is the
original mesh, which is why verification returns a verdict rather than throwing.

`validated` is reported, not enforced. It records whether install-ship had a
runtime manifest to enforce. Studio does not write the manifest yet, so
install-ship warns rather than blocking in that case, and this side matches that
deliberate decision: an unvalidated install renders and logs that its validation
and staleness were not confirmed. Blocking here would contradict the install
side and disable the only working path.

## Why the bytes are fetched rather than the URL handed to the loader

There is nothing to verify in a URL. The asset is fetched as bytes, hashed,
compared, and only then parsed, using the existing
`parseGltf: bytes => new GLTFLoader().parseAsync(bytes, "")` seam already used
for the hangar character and the compiled surface.

The empty base path is part of the contract, not an accident. A GLB parsed with
a resolvable base path can reference external `.bin` buffers and texture files,
and those would be fetched after the check and never verified — the hole would
survive in a narrower form. An installed spacecraft asset is therefore a single
self-contained file, which is what `install-ship` copies and what its receipt
records one digest for.

Digest verification follows the convention already in the client:
`compiled_surface_art.mjs` hashes archive bytes through `crypto.subtle.digest`
and refuses the archive on mismatch. A webview without Web Crypto fails rather
than skipping the check.

## Caching

One receipt describes every asset in its directory, and `installShipVisual` runs
once per spawned entity node. The parsed receipt is therefore memoized per
directory for the session, including a rejected fetch: retrying it for every
spawned NPC would be a request storm for an asset that is not going to appear.
`clearInstallReceiptCache()` exists for tests.

Both fetches use `cache: "no-store"`. A cached receipt must not vouch for bytes
that have since been reinstalled. If the two ever disagree the result is a
refusal and a console message, not a wrong hull.

## What a mismatch looks like in practice

Reinstall the asset with `ai3d install-ship`, which rewrites both the GLB and
its receipt entry atomically. A mismatch means the two have diverged — most
likely an interrupted copy, a manually edited file, or a GLB committed without
its receipt.

The receipt is written beside untracked local assets. Committing a GLB without
its receipt entry produces a refusal on every other checkout, which is the
intended failure: an asset nobody can verify does not render.

## Tests

`node --test js/game/*_test.mjs` — **820 passing, 0 failing** (810 before this
change).

- `ship_asset_receipt_test.mjs` — 7 tests: receipt location derivation, schema
  and shape rejection, digest agreement with the install side's SHA-256 of the
  same bytes, the verified case, fifteen distinct identity failures, and
  rejection of an inherited property as an install record.
- `ship_model_assets_test.mjs` — 8 tests, including the three that existed
  before: no request for an unregistered model, bow-axis fitting, invalid
  geometry, verified replacement preserving transform/ID/ring, missing and
  malformed and stale loads, nine refusal paths that must never reach the
  parser, an unvalidated install that renders with a warning, one receipt read
  across four spawned ships, and an entity that disappears mid-verification.

### CI on commit `e078e40`

All three triggered workflows passed. Two of them cover what could not be run
locally:

- **Build SpaceNova Linux server package** — `mix compile --warnings-as-errors`,
  `mix assets.deploy` and `mix release space_mmo` all succeeded. The asset
  deploy is the meaningful one here: it confirms the new `ship_asset_receipt.mjs`
  import resolves and bundles under esbuild, not merely under `node --test`.
- **Verify SOL free-flight mechanics** — `node --check` on the edited
  `stereo_view.js`, plus its targeted `mix test` and `node --test` suites.
- **Build SpaceNova Windows installer** — succeeded.

Still not run: the full `mix test` suite, `mix format --check-formatted`, and
therefore `mix precommit` as a whole; and any GUI, multiplayer or SBS check. No
Elixir source was changed by this work, so Elixir formatting and the Elixir test
suite are unaffected by it, but neither statement is a substitute for running
them.

## Outstanding

- Studio still does not write the runtime manifest; until it does, `validated`
  is false for every real install and staleness is unconfirmed at the source.
  That is AI3D-side work (`spacecraft_store_preview` in
  `apps/studio/src-tauri/src/spacecraft.rs`), blocked there on a build
  environment with `libwebkit2gtk-4.1-dev`.
- No spacecraft asset is registered, so this path has not run against a real
  GLB in a browser. First registration should confirm the console reports a
  verified load before the visual is relied on.
