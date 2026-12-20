#!/usr/bin/env bash
# repo-config.sh [key.path ...]: print the repo's .agents/repo.json after checking
# that every given key is set; otherwise print why to stderr and exit 1.
set -euo pipefail
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "repo.json: not found" >&2; exit 1; }
f="$root/.agents/repo.json"
[ -f "$f" ] || { echo "repo.json: not found" >&2; exit 1; }
jq empty "$f" 2>/dev/null || { echo "repo.json: invalid JSON" >&2; exit 1; }
for key in "$@"; do
  jq -e --arg k "$key" 'getpath($k | split(".")) != null' "$f" >/dev/null \
    || { echo "repo.json: missing key \"$key\"" >&2; exit 1; }
done
cat "$f"
