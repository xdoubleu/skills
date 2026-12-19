#!/usr/bin/env bash
# dod-gate.sh blocks push/PR creation until dod-mark.sh stamps HEAD.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
mkdir .claude && echo '{}' > .claude/repo.config.json

gate() { printf '{"tool_input":{"command":"%s"}}' "$1" | sh "$here/scripts/dod-gate.sh" 2>/dev/null; }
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
sh "$here/scripts/dod-mark.sh" >/dev/null
expect 0 "git push origin HEAD"
git -c user.email=t@t -c user.name=t commit -q --allow-empty -m two
expect 2 "git push origin HEAD"
echo dirty > f && git add f
if sh "$here/scripts/dod-mark.sh" 2>/dev/null; then echo "FAIL: marked dirty tree" >&2; exit 1; fi
FACTORY_JOB=1 expect 0 "git push"
mv .claude/repo.config.json .claude/x; mkdir .agents; echo '{}' > .agents/repo.json
expect 2 "git push"
rm -r .agents .claude
expect 0 "git push"
echo "dod-gate: ok"

# automerge-gate.sh blocks agent merges when the repo config says autoMerge: never.
git init -q merge && cd merge
mg() { printf '{"tool_input":{"command":"%s"}}' "$1" | sh "$here/scripts/automerge-gate.sh" 2>/dev/null; }
mexpect() { local code=0; mg "$2" || code=$?; [ "$code" = "$1" ] || { echo "FAIL: automerge '$2' exit $code, want $1" >&2; exit 1; }; }
mexpect 0 "gh pr merge --auto --squash"
mkdir .agents && echo '{"autoMerge":"small"}' > .agents/repo.json
mexpect 0 "gh pr merge --auto --squash"
echo '{"autoMerge":"never"}' > .agents/repo.json
mexpect 2 "gh pr merge --auto --squash"
mexpect 2 "gh pr create --fill && gh pr merge 12 --squash"
mexpect 2 "gh -R o/r pr merge 12"
mexpect 0 "gh pr create --fill"
mexpect 0 "gh pr view 12"
FACTORY_JOB=1 mexpect 2 "gh pr merge --auto"
echo "automerge-gate: ok"
