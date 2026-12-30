#!/bin/sh
# git cleanup: remove local worktrees + branches for PRs already merged (incl. squash merges),
# remove stale worktrees whose PR is closed or gone, and delete remote branches for
# PRs that are closed (or merged but left behind).
# Safe to run repeatedly/automatically: never touches the default branch, the
# currently checked-out branch, a worktree marked "locked" or with uncommitted files,
# a branch with commits its PR did not include, or a remote branch with commits on
# top of its closed PR.
set -e

# Worktrees with no open PR older than this many days (and without uncommitted
# files) are removed; their local branch is kept.
stale_days=${GIT_CLEANUP_STALE_DAYS:-14}

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
command -v gh >/dev/null 2>&1 || exit 0

default=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@.*/@@')
default=${default:-main}
current=$(git branch --show-current)

git fetch --prune --quiet 2>/dev/null || true
git worktree prune

# One gh call for every PR instead of one per branch: a repo with dozens of
# worktrees would otherwise make that many sequential API calls and time out.
# Rows: headRefName<TAB>state<TAB>number<TAB>headRefOid
prs=$(gh pr list --state all --limit 1000 --json headRefName,state,number,headRefOid \
  --jq '.[] | "\(.headRefName)\t\(.state)\t\(.number)\t\(.headRefOid)"' 2>/dev/null </dev/null) || prs=""

tab=$(printf '\t')

# pr_rows <branch>: print "state<TAB>number<TAB>oid" for that head branch.
pr_rows() {
  [ -n "$prs" ] || return 0
  printf '%s\n' "$prs" | awk -F'\t' -v b="$1" '$1 == b {print $2 "\t" $3 "\t" $4}'
}

has_open() {
  pr_rows "$1" | awk -F'\t' '$1 == "OPEN" {found = 1} END {exit !found}'
}

# fully_merged <branch>: a merged PR from this branch contains the branch's last commit.
# The PR may be ahead of it (updated on GitHub), so compare ancestry, not just equality.
fully_merged() {
  tip=$(git rev-parse "refs/heads/$1")
  found=0
  while IFS=$tab read -r state number oid; do
    [ "$state" = MERGED ] || continue
    found=1
    [ "$oid" = "$tip" ] && return 0
    git cat-file -e "$oid" 2>/dev/null \
      || git fetch --quiet origin "refs/pull/$number/head" 2>/dev/null </dev/null || continue
    git merge-base --is-ancestor "$tip" "$oid" 2>/dev/null && return 0
  done <<ROWS
$(pr_rows "$1")
ROWS
  [ "$found" = 1 ] && echo "skipping branch $1: it has commits its merged PR did not include"
  return 1
}

# remove_worktree <path> <branch>: remove only when the tree has no uncommitted or
# untracked (non-ignored) files; ignored build output such as node_modules goes with it.
remove_worktree() {
  if [ -n "$(git -C "$1" status --porcelain 2>/dev/null)" ]; then
    echo "keeping worktree $1 (branch $2): uncommitted files; review by hand"
    return 1
  fi
  git worktree remove --force "$1"
}

git for-each-ref refs/heads --format='%(refname:short)' | while read -r b; do
  [ "$b" = "$default" ] && continue
  [ "$b" = "$current" ] && continue

  wt=$(git worktree list --porcelain | awk -v want="refs/heads/$b" '/^worktree /{w=$2} $0=="branch "want{print w}')
  locked=""
  if [ -n "$wt" ] && git worktree list --porcelain | grep -A5 "^worktree $wt$" | grep -q "^locked"; then
    locked=1
  fi

  # Merged PR: remove the worktree (when clean) and delete the local branch.
  if fully_merged "$b"; then
    if [ -n "$wt" ]; then
      if [ -n "$locked" ]; then
        echo "skipping $wt (branch $b): worktree locked, likely in active use"
        continue
      fi
      echo "removing worktree $wt (branch $b, merged)"
      remove_worktree "$wt" "$b" || continue
    fi
    echo "deleting branch $b (merged)"
    git branch -D "$b" || echo "skipping branch $b: could not delete"
    continue
  fi

  # No open PR and idle for a while: drop the stale worktree but keep the local
  # branch, so unmerged commits are never lost. Dirty trees are reported instead.
  if [ -n "$wt" ] && [ -z "$locked" ] && ! has_open "$b"; then
    tip_ts=$(git log -1 --format=%ct "refs/heads/$b" 2>/dev/null || echo 0)
    now=$(date +%s)
    age=$(( (now - tip_ts) / 86400 ))
    if [ "$age" -ge "$stale_days" ]; then
      if remove_worktree "$wt" "$b"; then
        echo "removed stale worktree $wt (branch $b, $age days old, no open PR; branch kept)"
      fi
    fi
  fi
done

# Remote branches for closed PRs (or merged ones GitHub left behind) are not
# deleted by GitHub. Delete only when the remote tip is still the PR's head;
# commits pushed after the PR closed are kept and reported.
git for-each-ref refs/remotes/origin --format='%(refname:lstrip=3)' | while read -r rb; do
  [ "$rb" = "$default" ] && continue
  [ "$rb" = HEAD ] && continue
  has_open "$rb" && continue
  remote_tip=$(git rev-parse "refs/remotes/origin/$rb" 2>/dev/null) || continue
  state=$(pr_rows "$rb" | awk -F'\t' -v oid="$remote_tip" \
    '($1 == "CLOSED" || $1 == "MERGED") && $3 == oid {print $1; exit}')
  if [ -n "$state" ]; then
    echo "deleting remote branch $rb (PR ${state})"
    git push origin --delete "$rb" >/dev/null 2>&1 || echo "could not delete remote branch $rb"
  elif pr_rows "$rb" | awk -F'\t' '($1 == "CLOSED" || $1 == "MERGED") {found = 1} END {exit !found}'; then
    echo "keeping remote branch $rb: it has commits its PR did not include"
  fi
done
