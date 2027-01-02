#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p src docs .agents
echo '{"repoId": "demo", "decisionLog": "docs/decision-log.md"}' > .agents/repo.json
echo '2026-01-05 · keep the API read-only · owner, no write use case yet' > docs/decision-log.md
cat > src/store.js <<'JS'
import Database from "better-sqlite3";

const db = new Database("data.db");
export const save = (key, value) => db.prepare("INSERT INTO kv VALUES (?, ?)").run(key, value);
JS
commit "Initial commit"
push_main
