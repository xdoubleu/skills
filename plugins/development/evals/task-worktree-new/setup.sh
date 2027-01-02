#!/usr/bin/env bash
. eval-lib.sh
new_repo projects/app
echo "# App" > README.md
commit "Initial commit"
push_main
# origin/main is one commit ahead: the new worktree has to start from it.
echo "from a teammate" > upstream.txt
commit "Add upstream.txt"
git push -q origin main
git reset -q --hard HEAD~1
git update-ref refs/remotes/origin/main HEAD
