#!/bin/sh
# git cleanup: remove worktrees + local branches for PRs already merged (incl. squash merges).
# Safe to run repeatedly/automatically: never touches the default branch, the
# currently checked-out branch, a worktree marked "locked" or with uncommitted files,
# or a branch with commits its merged PR did not include.
set -e

# fully_merged <branch>: a merged PR from this branch contains the branch's last commit.
# The PR may be ahead of it (updated on GitHub), so compare ancestry, not just equality.
fully_merged() {
  tip=$(git rev-parse "refs/heads/$1")
  prs=$(gh pr list --state merged --head "$1" --json number,headRefOid \
    --jq '.[] | "\(.number) \(.headRefOid)"' 2>/dev/null </dev/null) || return 1
  [ -n "$prs" ] || return 1
  while read -r number oid; do
    [ "$oid" = "$tip" ] && return 0
    git cat-file -e "$oid" 2>/dev/null \
      || git fetch --quiet origin "refs/pull/$number/head" 2>/dev/null </dev/null || continue
    git merge-base --is-ancestor "$tip" "$oid" 2>/dev/null && return 0
  done <<PRS
$prs
PRS
  echo "skipping branch $1: it has commits its merged PR did not include"
  return 1
}

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

default=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@.*/@@')
default=${default:-main}
current=$(git branch --show-current)

git fetch --prune --quiet 2>/dev/null || true
git worktree prune

git for-each-ref refs/heads --format='%(refname:short)' | while read -r b; do
  [ "$b" = "$default" ] && continue
  [ "$b" = "$current" ] && continue

  fully_merged "$b" || continue

  wt=$(git worktree list --porcelain | awk -v want="refs/heads/$b" '/^worktree /{w=$2} $0=="branch "want{print w}')
  if [ -n "$wt" ]; then
    if git worktree list --porcelain | grep -A5 "^worktree $wt$" | grep -q "^locked"; then
      echo "skipping $wt (branch $b): worktree locked, likely in active use"
      continue
    fi
    echo "removing worktree $wt (branch $b, merged)"
    git worktree remove "$wt" || { echo "skipping branch $b: could not remove worktree (uncommitted files?)"; continue; }
  fi

  echo "deleting branch $b (merged)"
  git branch -D "$b" || echo "skipping branch $b: could not delete"
done
