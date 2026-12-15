#!/usr/bin/env bash
# Explicit isolated development client. No writes to installed release data.
set -euo pipefail
cd "$(dirname "$0")/.."
world=a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae
equipment=0dff4a25701e56256de5189836bb931dc3d47546b543294a36e351b9822d5aec
zone=assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg
model=assets/equipment/territorial-claim/revisions/0001/equipment-bea685fa.glb
printf '%s  %s\n' "$world" "$zone" "$equipment" "$model" | sha256sum -c -
export XDG_DATA_HOME="$PWD/tmp/local-equipment-playtest"
export SPACENOVA_LOCAL_PLAYTEST=1
data="$XDG_DATA_HOME/game.sbs.space"
install -D -m 644 "$zone" "$data/world-assets/$world/continental_gateway.eqg"
install -D -m 644 "$model" "$data/equipment-assets/$equipment/model.glb"
printf 'Local development assets staged; select http://127.0.0.1:4000 in the launcher.\n'
npm ci --prefix apps/spacenova_web/assets
npm ci --prefix clients/tauri
npm run --prefix clients/tauri dev
