#!/usr/bin/env bash
# Isolated desktop development client; content comes from the server patcher.
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_DATA_HOME="$PWD/tmp/local-equipment-playtest"
export CI=true
printf 'Select http://127.0.0.1:4000 in the launcher; content downloads from Phoenix.\n'
npm ci --prefix apps/spacenova_web/assets
npm ci --prefix clients/tauri
npm run --prefix clients/tauri dev
