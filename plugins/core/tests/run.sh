#!/usr/bin/env bash
# Runs every test suite of the core plugin.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/task-lifecycle.sh"
bash "$here/doc-budgets.sh"
bash "$here/git-cleanup.sh"
bash "$here/pr-stop-guard.sh"
bash "$here/opencode-plugin.sh"
