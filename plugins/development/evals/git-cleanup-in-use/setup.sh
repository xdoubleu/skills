#!/usr/bin/env bash
. eval-lib.sh
use_fake_gh
new_repo repo
echo .worktrees/ > .gitignore
commit "Initial commit"
branch feat-login MERGED
branch feat-export MERGED
branch feat-theme MERGED
git worktree add -q .worktrees/feat-export feat-export
git worktree lock --reason "agent running" .worktrees/feat-export
finish_prs
git switch -q feat-theme
