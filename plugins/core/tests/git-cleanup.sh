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

# A closed PR's remote branch is deleted; the local branch and its worktree stay.
cleanup git-cleanup-merged '
  jq "map(if .headRefName == \"feat-search\" then .state = \"CLOSED\" else . end)" .git/fake-prs.json > p && mv p .git/fake-prs.json'
expect closed-remote "feat-search main spike-cache"
[ -z "$(git ls-remote --heads origin feat-search)" ] || { echo "FAIL: git-cleanup kept a closed PR's remote branch" >&2; exit 1; }
[ -d .worktrees/feat-search ] || { echo "FAIL: git-cleanup removed a fresh worktree with a closed PR" >&2; exit 1; }

# The remote branch got commits after the PR closed: keep it, don't lose them.
cleanup git-cleanup-merged '
  jq "map(if .headRefName == \"feat-search\" then .state = \"CLOSED\" else . end)" .git/fake-prs.json > p && mv p .git/fake-prs.json
  echo after > .worktrees/feat-search/after.txt
  git -C .worktrees/feat-search add after.txt
  git -C .worktrees/feat-search commit -qm "After close"
  git -C .worktrees/feat-search push -q origin feat-search'
expect closed-remote-new-commits "feat-search main spike-cache"
[ -n "$(git ls-remote --heads origin feat-search)" ] || { echo "FAIL: git-cleanup deleted a remote branch with commits after its PR" >&2; exit 1; }

# Stale worktrees with no open PR: a clean one goes (branch kept), a dirty one stays.
rm -rf "$tmp/run" "$HOME" && mkdir -p "$tmp/run" "$HOME"
(
  cd "$tmp/run" && . eval-lib.sh && use_fake_gh && new_repo repo
  echo .worktrees/ > .gitignore
  commit "Initial commit"
  branch abandoned none
  branch abandoned-dirty none
  branch open-one OPEN
  git worktree add -q .worktrees/abandoned abandoned
  git worktree add -q .worktrees/abandoned-dirty abandoned-dirty
  echo wip > .worktrees/abandoned-dirty/dirty.txt
  git worktree add -q .worktrees/open-one open-one
  finish_prs
  out=$(GIT_CLEANUP_STALE_DAYS=0 sh "$here/skills/git-cleanup/scripts/git-cleanup.sh" 2>&1)
  left=$(git for-each-ref refs/heads --format='%(refname:short)' | xargs)
  [ "$left" = "abandoned abandoned-dirty main open-one" ] \
    || { echo "FAIL: git-cleanup stale kept '$left'" >&2; exit 1; }

  [ ! -e .worktrees/abandoned ] || { echo "FAIL: git-cleanup kept a stale clean worktree" >&2; exit 1; }
  [ -f .worktrees/abandoned-dirty/dirty.txt ] || { echo "FAIL: git-cleanup removed a dirty worktree" >&2; exit 1; }
  [ -d .worktrees/open-one ] || { echo "FAIL: git-cleanup removed an open-PR worktree" >&2; exit 1; }
  grep -q "keeping worktree .*abandoned-dirty.*uncommitted" <<<"$out" \
    || { echo "FAIL: git-cleanup did not report the dirty worktree" >&2; exit 1; }
)
echo "git-cleanup: ok"
