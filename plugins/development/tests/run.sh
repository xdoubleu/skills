#!/usr/bin/env bash
# Runs every test suite of the development plugin.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/development.sh"
bash "$here/git-cleanup.sh"
bash "$here/pr-stop-guard.sh"
bash "$here/opencode-plugin.sh"
