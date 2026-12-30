#!/bin/sh
# Verify and stamp HEAD as having passed the definition of done. Runs or verifies
# the configured preflight/full-local checks via dod-run.sh; refuses on a dirty
# tracked tree or any failing gate.
set -eu

dir=$(cd "$(dirname "$0")" && pwd)
root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "dod-mark: not a git repo" >&2
  exit 1
}
cd "$root"
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "dod-mark: uncommitted tracked changes; commit them, then rerun the gates" >&2
  exit 1
fi
sh "$dir/dod-run.sh"
proof=$(git rev-parse --git-path dod-proof)
stamp=$(git rev-parse --git-path dod-pass)
head=$(git rev-parse HEAD)
jq --arg head "$head" '.head = $head' "$proof" >"$stamp.tmp"
mv "$stamp.tmp" "$stamp"
summary=$(jq -r 'if .noDod then "no definition of done"
  else ([.commands[] | "\(.label)=\(.status)"] | join(", ")) end' "$stamp")
echo "dod: stamped $(git rev-parse --short HEAD) ($summary)"
