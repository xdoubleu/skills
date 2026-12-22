#!/usr/bin/env bash
# git-cleanup.sh, run on the behaviour evals' repos with their fake gh.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" PATH="$here/evals/bin:$PATH"

# cleanup <case> [command]: build the case's repo, run command in it, then the script.
cleanup() {
  rm -rf "$tmp/run" "$HOME" && mkdir -p "$tmp/run" "$HOME"
  cd "$tmp/run" && "$here/evals/$1/setup.sh" && cd repo
  eval "${2:-}"
  sh "$here/skills/git-cleanup/scripts/git-cleanup.sh" >/dev/null 2>&1
}
expect() { # expect <label> <branches left>
  local left; left=$(git for-each-ref refs/heads --format='%(refname:short)' | xargs)
  [ "$left" = "$2" ] || { echo "FAIL: git-cleanup $1: left '$left', want '$2'" >&2; exit 1; }
}

cleanup git-cleanup-merged
expect merged "feat-search main spike-cache"
[ ! -e .worktrees/fix-typo ] || { echo "FAIL: git-cleanup kept a merged worktree" >&2; exit 1; }
cleanup git-cleanup-in-use
expect in-use "feat-export feat-theme main"
cleanup git-cleanup-new-work
expect new-work "feat-export main"
cleanup git-cleanup-merged 'echo wip > .worktrees/fix-typo/wip.txt'
expect dirty-worktree "feat-search fix-typo main spike-cache"
[ -f .worktrees/fix-typo/wip.txt ] || { echo "FAIL: git-cleanup deleted uncommitted work" >&2; exit 1; }
# The PR got a commit on GitHub after the last local one: nothing local is lost.
cleanup git-cleanup-merged '
  oid=$(git commit-tree -p feat-login -m "Update branch" "feat-login^{tree}")
  jq --arg o "$oid" "map(if .headRefName == \"feat-login\" then .headRefOid = \$o else . end)" .git/fake-prs.json > p && mv p .git/fake-prs.json'
expect behind-pr "feat-search main spike-cache"
echo "git-cleanup: ok"
