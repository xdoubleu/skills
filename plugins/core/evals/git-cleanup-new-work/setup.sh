#!/usr/bin/env bash
. eval-lib.sh
use_fake_gh
new_repo repo
echo .worktrees/ > .gitignore
commit "Initial commit"
branch feat-login MERGED
branch feat-export MERGED
# Work committed after the merge exists nowhere else.
git switch -q feat-export
echo "follow-up" > follow-up.txt
commit "Handle empty exports"
git switch -q main
finish_prs
