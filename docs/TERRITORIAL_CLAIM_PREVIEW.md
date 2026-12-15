# Territorial Claim local inspection

The first step integrates the actual saved AI3D GLB, not a game-side
procedural duplicate. It does not enable land claims or change the launcher
gate. The local diagnostic is an explicit opt-in build and never imports the
artist's project directory or credentials.

1. In AI3D Studio open the Territorial Claim design, **Save design**, then
   **Generate local GLB**. The design, preview and preview manifest must match.
2. In the AI3D checkout use `python3 -m ai3d install-industrial /path/to/territorial-claim.json --spacenova ~/SpaceNova`.
   The CLI verifies the source design digest, GLB digest, dimensions, and local
   interaction metadata and stages the GLB/manifest in ignored `tmp/industrial-preview`.
3. In the game checkout run `SPACENOVA_INDUSTRIAL_PREVIEW=1 ./scripts/spacenova`.
   Choose Linux build (2). Install the local diagnostic package using
   `sudo apt install --reinstall ./dist/releases/spacenova-linux-x64.deb`.
   Do not publish this package. Normal builds omit the local preview.
4. Open the launcher, choose **Test locally bundled Atlas / 3D / SBS graphics**,
   then **Territorial Claim (local)**. The game renderer verifies the manifest,
   bytes, and imported bounds before showing the model on a metre-scale grid
   with its interaction range. The view has no server connection or claim actions.

Actual world placement must come from a verified surface position and server
claim authorization; the current world collision and published-content gate
remain unchanged. No ownership record, inventory grant, construction or
research requirement is implemented here. The source asset bytes are generated
on the author's workstation and are not committed. Tests cover the manifest
contract; local build/render and actual asset transfer remain to be verified.
