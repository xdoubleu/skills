#!/usr/bin/env bash
# dod-gate.sh blocks push/PR creation until dod-mark.sh stamps HEAD.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
mkdir .agents && echo '{}' > .agents/repo.json

gate() { printf '{"tool_input":{"command":"%s"}}' "$1" | sh "$here/skills/dod/scripts/dod-gate.sh" 2>/dev/null; }
expect() { # expect <code> <command>
  local code=0; gate "$2" || code=$?
  [ "$code" = "$1" ] || { echo "FAIL: '$2' exit $code, want $1" >&2; exit 1; }
}

expect 0 "ls -la"
expect 0 "git status"
expect 0 "git commit -m push"
expect 2 "git push -u origin HEAD"
expect 2 "git -C x push"
expect 2 "make lint && gh pr create --fill"
sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null
expect 0 "git push origin HEAD"
git -c user.email=t@t -c user.name=t commit -q --allow-empty -m two
expect 2 "git push origin HEAD"
echo dirty > f && git add f
if sh "$here/skills/dod/scripts/dod-mark.sh" 2>/dev/null; then echo "FAIL: marked dirty tree" >&2; exit 1; fi
FACTORY_JOB=1 expect 0 "git push"
rm -r .agents
expect 0 "git push"
# The repo the command targets is checked, not the shell's.
mkdir other && (cd other && git init -q . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one && mkdir .agents && echo '{}' > .agents/repo.json)
mkdir .agents && echo '{}' > .agents/repo.json
expect 2 "git -C other push"
expect 2 "cd other && git push"
(cd other && sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null)
expect 0 "git -C other push"
expect 0 "cd other && git push origin main"
expect 0 "cd $tmp/other && git push"
expect 2 "git push"
echo "dod-gate: ok"

# repo-config.sh checks the config and the keys asked for.
cfg() { sh "$here/skills/repo-config/scripts/repo-config.sh" "$@" 2>&1; }
cd "$tmp" && rm -rf .agents && mkdir .agents
[ "$(cfg)" = "repo.json: not found" ] || { echo "FAIL: repo-config missing file" >&2; exit 1; }
echo '{' > .agents/repo.json
[ "$(cfg)" = "repo.json: invalid JSON" ] || { echo "FAIL: repo-config invalid JSON" >&2; exit 1; }
echo '{"repoId":"r","board":{"getTask":"t"}}' > .agents/repo.json
[ "$(cfg repoId board.getTask | jq -r .repoId)" = r ] || { echo "FAIL: repo-config keys present" >&2; exit 1; }
[ "$(cfg board.moveTask)" = 'repo.json: missing key "board.moveTask"' ] || { echo "FAIL: repo-config missing key" >&2; exit 1; }
echo "repo-config: ok"
