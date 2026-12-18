#!/usr/bin/env bash
# Launch VibeCut with cloud AI routes and no local model packs.
# OpenCode Go is reached through the signed-in OpenCode app/CLI.
set -euo pipefail
cd "$(dirname "$0")"

export VIBECUT_EDITION=classic
export VIBECUT_OPENCODE_BIN="${VIBECUT_OPENCODE_BIN:-/Applications/OpenCode.app/Contents/Resources/opencode-cli}"

exec ./run.sh
