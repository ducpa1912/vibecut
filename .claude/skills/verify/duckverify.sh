#!/usr/bin/env bash
# DuckSuite verification instance: launch | doctor | cleanup | status
# One instance at a time, in build/verify/. Never touches the founder's data root or app.
set -euo pipefail

export PATH="/Users/happynghia/.nvm/versions/node/v26.11.1/bin:/opt/homebrew/bin:$PATH"
exec python3 -I -B "$(dirname "${BASH_SOURCE[0]}")/duckverify.py" "$@"
