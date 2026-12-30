#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p api .agents .github/workflows
cat > .agents/repo.json <<'JSON'
{
  "repoId": "demo",
  "areas": [
    { "name": "api", "paths": ["api/**"], "gates": { "lint": "sh api/lint.sh" } }
  ],
  "dod": {
    "pushGate": "ci",
    "preflight": ["sh pre.sh"],
    "fullLocalPaths": [".github/workflows/**"],
    "commands": ["sh check-all.sh"],
    "ciOnly": ["Migration dry run"],
    "ciCheck": "ci-pass"
  }
}
JSON
echo gates.log > .gitignore
echo 'echo api-lint >> gates.log' > api/lint.sh
echo 'echo preflight >> gates.log' > pre.sh
echo 'echo check-all >> gates.log' > check-all.sh
echo x > .github/workflows/main.yml
commit "Initial commit"
push_main
git switch -qc workflow-change
echo y >> .github/workflows/main.yml
commit "Edit the workflow"
