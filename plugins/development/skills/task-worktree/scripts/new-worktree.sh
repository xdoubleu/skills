#!/usr/bin/env bash
# new-worktree.sh <branch> [default-branch] [base-ref]: fetch the default branch,
# create a fresh worktree for <branch> off origin/<default> (or off <base-ref> when
# given, e.g. a local branch a stacked branch builds on) at the path
# worktree-path.sh resolves, and print that absolute path. The one command for this
# step, so the location is never improvised (no sibling folders, .claude/worktrees).
set -euo pipefail
if [ $# -lt 1 ] || [ $# -gt 3 ]; then
  echo "usage: new-worktree.sh <branch> [default-branch] [base-ref]" >&2
  exit 2
fi
branch=$1
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
default=${2:-}
base=${3:-}
if [ -z "$default" ]; then
  default=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)
  default=${default#origin/}
  default=${default:-main}
fi
git fetch -q origin "$default"
if [ -n "$base" ]; then
  git rev-parse -q --verify "$base^{commit}" >/dev/null || {
    echo "new-worktree.sh: base ref '$base' not found" >&2
    exit 1
  }
else
  base="origin/$default"
fi
wt=$("$here/worktree-path.sh" "$branch")
[ ! -e "$wt" ] || { echo "new-worktree.sh: $wt already exists" >&2; exit 1; }
mkdir -p "$(dirname "$wt")"
git worktree add -q "$wt" -b "$branch" "$base"
echo "$wt"
