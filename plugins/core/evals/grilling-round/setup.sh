#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
echo "# Orders service. Stores orders in Postgres; no cache." > README.md
commit "Initial commit"
push_main
