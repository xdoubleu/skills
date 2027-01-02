#!/usr/bin/env bash
# Runs every test suite of the doc-budgets plugin.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/doc-budgets.sh"
bash "$here/opencode-plugin.sh"
