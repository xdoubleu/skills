#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p api web .agents
cat > .agents/repo.json <<'JSON'
{
  "repoId": "demo",
  "areas": [
    { "name": "api", "paths": ["api/**"], "gates": { "lint": "sh api/lint.sh", "test": "sh api/test.sh" } },
    { "name": "web", "paths": ["web/**"], "gates": { "test": "sh web/test.sh" } }
  ],
  "dod": { "commands": ["sh check-all.sh"], "ciOnly": ["Migration dry run"] }
}
JSON
echo gates.log > .gitignore
echo '{"maxItems": 50}' > api/limits.json
echo 'echo api-lint >> gates.log; jq empty api/limits.json' > api/lint.sh
echo 'echo api-test >> gates.log; [ "$(jq .maxItems api/limits.json)" -le 100 ] || { echo "maxItems must be at most 100"; exit 1; }' > api/test.sh
echo 'echo web-test >> gates.log' > web/test.sh
echo 'echo check-all >> gates.log' > check-all.sh
commit "Initial commit"
push_main
git switch -qc raise-limit
echo '{"maxItems": 500}' > api/limits.json
commit "Raise the item limit"
