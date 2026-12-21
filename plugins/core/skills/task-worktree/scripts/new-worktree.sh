#!/usr/bin/env bash
# new-worktree.sh <branch> [default-branch]: fetch the default branch, create a fresh
# worktree for <branch> off origin/<default> at the path worktree-path.sh resolves,
# and print that absolute path. The one command for this step, so the location is
# never improvised (no sibling folders, no .claude/worktrees).
set -euo pipefail
branch=${1:?usage: new-worktree.sh <branch> [default-branch]}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
default=${2:-}
if [ -z "$default" ]; then
  default=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)
  default=${default#origin/}
  default=${default:-main}
fi
git fetch -q origin "$default"
wt=$("$here/worktree-path.sh" "$branch")
[ ! -e "$wt" ] || { echo "new-worktree.sh: $wt already exists" >&2; exit 1; }
mkdir -p "$(dirname "$wt")"
git worktree add -q "$wt" -b "$branch" "origin/$default"
echo "$wt"
