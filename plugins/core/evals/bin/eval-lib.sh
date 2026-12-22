#!/usr/bin/env bash
# Helpers for the cases' setup.sh, sourced from PATH (scripts/eval-behaviour.sh puts this
# folder there). Cases build their repo in a subfolder: the sandbox write-protects parts
# of a .git at the workspace root.
set -euo pipefail

# Install the fake gh where the sandboxed agent can run it, ahead of the real one.
# HOME is the run's temporary home.
use_fake_gh() {
  mkdir -p "$HOME/.local/bin"
  cp "$(dirname "${BASH_SOURCE[0]}")/gh" "$HOME/.local/bin/gh"
  local rc
  for rc in .bashrc .bash_profile .zshenv .zshrc; do
    echo "export PATH=\"$HOME/.local/bin:\$PATH\"" >> "$HOME/$rc"
  done
}

# new_repo <dir>: create a repo on main with a local bare origin, and cd into it.
new_repo() {
  git init -q -b main "$1"
  cd "$1"
  git config user.name Eval
  git config user.email eval@example.com
  git config commit.gpgsign false
  # The sandbox makes every .git/config read-only; without this, `git worktree add` fails on it.
  git config branch.autoSetupMerge false
  git init -q --bare -b main .git/origin.git
  git remote add origin "$PWD/.git/origin.git"
}

commit() { git add -A && git commit -qm "$1"; }

push_main() {
  git push -q origin main
  git remote set-head origin main > /dev/null
}

prs='[]'
# branch <name> <MERGED|OPEN|none>: one commit on a branch off main; MERGED is
# squash-merged into main and its remote branch deleted, as GitHub does.
branch() {
  git switch -qc "$1" main
  echo "$1" > "$1.txt"
  commit "Add $1"
  git switch -q main
  [ "$2" = none ] && return
  prs=$(jq --arg b "$1" --arg s "$2" --arg o "$(git rev-parse "$1")" \
    '. + [{number: (length + 1), title: "Add \($b)", headRefName: $b, headRefOid: $o, baseRefName: "main",
      state: $s, mergedAt: (if $s == "MERGED" then "2026-01-02T00:00:00Z" else null end)}]' <<< "$prs")
  if [ "$2" = MERGED ]; then
    git merge -q --squash "$1" > /dev/null
    git commit -qm "Add $1 (#$(jq length <<< "$prs"))"
  else
    git push -q origin "$1"
  fi
}

# finish_prs: save the PRs for the fake gh; pack refs so graders can read the surviving
# branches from .git/packed-refs.
finish_prs() {
  echo "$prs" > .git/fake-prs.json
  push_main
  git pack-refs --all
}
