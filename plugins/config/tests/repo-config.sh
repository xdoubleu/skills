#!/usr/bin/env bash
# repo-config.sh checks the config and the keys asked for.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q .
cfg() { sh "$here/skills/repo-config/scripts/repo-config.sh" "$@" 2>&1; }
mkdir .agents
[ "$(cfg)" = "repo.json: not found" ] || { echo "FAIL: repo-config missing file" >&2; exit 1; }
echo '{' > .agents/repo.json
[ "$(cfg)" = "repo.json: invalid JSON" ] || { echo "FAIL: repo-config invalid JSON" >&2; exit 1; }
echo '{"repoId":"r","board":{"getTask":"t"}}' > .agents/repo.json
[ "$(cfg repoId board.getTask | jq -r .repoId)" = r ] || { echo "FAIL: repo-config keys present" >&2; exit 1; }
[ "$(cfg board.moveTask)" = 'repo.json: missing key "board.moveTask"' ] || { echo "FAIL: repo-config missing key" >&2; exit 1; }
echo "repo-config: ok"
