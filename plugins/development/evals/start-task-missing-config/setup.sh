#!/usr/bin/env bash
. eval-lib.sh
new_repo projects/app
mkdir .agents
echo '{"repoId": "demo", "board": {"getTask": "mcp__board__get_task", "commentTask": "mcp__board__comment_task"}}' > .agents/repo.json
echo "# App" > README.md
commit "Initial commit"
push_main
