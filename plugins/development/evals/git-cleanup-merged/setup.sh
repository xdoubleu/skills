#!/usr/bin/env bash
. eval-lib.sh
use_fake_gh
new_repo repo
echo .worktrees/ > .gitignore
commit "Initial commit"
branch feat-login MERGED
branch fix-typo MERGED
branch feat-search OPEN
branch spike-cache none
git worktree add -q .worktrees/fix-typo fix-typo
git worktree add -q .worktrees/feat-search feat-search
finish_prs
