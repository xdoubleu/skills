#!/usr/bin/env bash
# Runs every test suite of the config plugin.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/repo-config.sh"
