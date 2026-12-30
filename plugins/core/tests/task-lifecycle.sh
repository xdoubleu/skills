#!/usr/bin/env bash
# dod-gate.sh blocks push/PR creation until dod-mark.sh stamps HEAD.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
mkdir .agents && echo '{}' > .agents/repo.json

gate() { printf '{"tool_input":{"command":"%s"}}' "$1" | sh "$here/skills/dod/scripts/dod-gate.sh" 2>/dev/null; }
expect() { # expect <code> <command>
  local code=0; gate "$2" || code=$?
  [ "$code" = "$1" ] || { echo "FAIL: '$2' exit $code, want $1" >&2; exit 1; }
}

expect 0 "ls -la"
expect 0 "git status"
expect 0 "git commit -m push"
expect 2 "git push -u origin HEAD"
expect 2 "git -C x push"
expect 2 "make lint && gh pr create --fill"
sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null
expect 0 "git push origin HEAD"
git -c user.email=t@t -c user.name=t commit -q --allow-empty -m two
expect 2 "git push origin HEAD"
echo dirty > f && git add f
if sh "$here/skills/dod/scripts/dod-mark.sh" 2>/dev/null; then echo "FAIL: marked dirty tree" >&2; exit 1; fi
FACTORY_JOB=1 expect 0 "git push"
rm -r .agents
expect 0 "git push"
# The repo the command targets is checked, not the shell's.
mkdir other && (cd other && git init -q . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one && mkdir .agents && echo '{}' > .agents/repo.json)
mkdir .agents && echo '{}' > .agents/repo.json
expect 2 "git -C other push"
expect 2 "cd other && git push"
(cd other && sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null)
expect 0 "git -C other push"
expect 0 "cd other && git push origin main"
expect 0 "cd $tmp/other && git push"
expect 2 "git push"
echo "dod-gate: ok"

# repo-config.sh checks the config and the keys asked for.
cfg() { sh "$here/skills/repo-config/scripts/repo-config.sh" "$@" 2>&1; }
cd "$tmp" && rm -rf .agents && mkdir .agents
[ "$(cfg)" = "repo.json: not found" ] || { echo "FAIL: repo-config missing file" >&2; exit 1; }
echo '{' > .agents/repo.json
[ "$(cfg)" = "repo.json: invalid JSON" ] || { echo "FAIL: repo-config invalid JSON" >&2; exit 1; }
echo '{"repoId":"r","board":{"getTask":"t"}}' > .agents/repo.json
[ "$(cfg repoId board.getTask | jq -r .repoId)" = r ] || { echo "FAIL: repo-config keys present" >&2; exit 1; }
[ "$(cfg board.moveTask)" = 'repo.json: missing key "board.moveTask"' ] || { echo "FAIL: repo-config missing key" >&2; exit 1; }
echo "repo-config: ok"

# dod-plan.sh evaluates areas and dod.fullLocalPaths from config for the diff.
mkdir "$tmp/plan" && cd "$tmp/plan"
git init -q -b main .
git config user.email t@t && git config user.name t
mkdir -p .agents api docs config .github/workflows
cat > .agents/repo.json <<'JSON'
{
  "repoId": "demo",
  "defaultBranch": "main",
  "areas": [
    { "name": "api", "paths": ["api/**"], "gates": { "lint": "sh api/lint.sh", "test": "sh api/test.sh" } }
  ],
  "dod": {
    "pushGate": "ci",
    "preflight": ["sh pre.sh"],
    "fullLocalPaths": [".github/**", "Makefile", "config/deploy*.yml"],
    "commands": ["sh full.sh"],
    "ciOnly": ["Mac"],
    "ciCheck": "ci-pass"
  }
}
JSON
echo api > api/a.go
git add . && git commit -qm base
git switch -qc topic
plan() { sh "$here/skills/dod/scripts/dod-plan.sh"; }
labels() { jq -r '[.localCommands[].label] | join(",")' <<<"$1"; }
commands() { jq -r '[.localCommands[].command] | join(",")' <<<"$1"; }
delegated() { jq -r '[.delegatedCommands[].command] | join(",")' <<<"$1"; }
fail_plan() { echo "FAIL: dod-plan $*" >&2; exit 1; }

# App change: matching area gates + preflight locally, full command delegated.
echo y >> api/a.go
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = false ] || fail_plan "app change must not be fullLocal"
[ "$(jq -r '.areas | join(",")' <<<"$p")" = api ] || fail_plan "api area did not match"
[ "$(labels "$p")" = "api/lint,api/test,preflight" ] || fail_plan "app labels: $(labels "$p")"
[ "$(commands "$p")" = "sh api/lint.sh,sh api/test.sh,sh pre.sh" ] || fail_plan "app commands: $(commands "$p")"
[ "$(delegated "$p")" = "sh full.sh" ] || fail_plan "app delegated: $(delegated "$p")"
[ "$(jq -r '.ciOnly | join(",")' <<<"$p")" = Mac ] || fail_plan "ciOnly missing"
[ "$(jq -r .ciCheck <<<"$p")" = ci-pass ] || fail_plan "ciCheck missing"
git checkout -q -- api/a.go

# Docs change: no area gates; still preflight, full command delegated.
mkdir -p docs && echo doc > docs/readme.md
p=$(plan)
[ "$(jq -r '.areas | length' <<<"$p")" = 0 ] || fail_plan "docs matched an area"
[ "$(labels "$p")" = preflight ] || fail_plan "docs labels: $(labels "$p")"
[ "$(delegated "$p")" = "sh full.sh" ] || fail_plan "docs delegated: $(delegated "$p")"
rm -r docs

# Workflow change: fullLocalPaths promotes dod.commands to local (untracked too).
echo y > .github/workflows/ci.yml
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = true ] || fail_plan "workflow change not fullLocal"
[ "$(jq -r '.fullLocalMatches | join(",")' <<<"$p")" = .github/workflows/ci.yml ] || fail_plan "workflow match missing"
[ "$(commands "$p")" = "sh pre.sh,sh full.sh" ] || fail_plan "workflow commands: $(commands "$p")"
[ "$(labels "$p")" = "preflight,dod.commands" ] || fail_plan "workflow labels: $(labels "$p")"
[ "$(delegated "$p")" = "" ] || fail_plan "workflow delegated: $(delegated "$p")"
git add .github/workflows/ci.yml && git commit -qm workflow
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = true ] || fail_plan "committed workflow change not fullLocal"

# Deploy config glob and nested workflow paths match; glob star crosses /.
rm -rf .github
echo y > config/deploy.api.yml
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = true ] || fail_plan "deploy config not fullLocal"
[ "$(jq -r '.fullLocalMatches | join(",")' <<<"$p")" = config/deploy.api.yml ] || fail_plan "deploy match missing"
rm config/deploy.api.yml

# Hosted-runtime-only paths stay delegated to CI even when they match fullLocalPaths.
jq '.dod.fullLocalSkipPaths = [".github/workflows/**"]' .agents/repo.json > .agents/repo.json.tmp && mv .agents/repo.json.tmp .agents/repo.json
mkdir -p .github/workflows
echo y > .github/workflows/ci.yml
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = false ] || fail_plan "hosted-runtime workflow change must not be fullLocal"
[ "$(jq -r '.fullLocalSkipMatches | join(",")' <<<"$p")" = .github/workflows/ci.yml ] || fail_plan "workflow skip match missing"
[ "$(labels "$p")" = preflight ] || fail_plan "skipped workflow labels: $(labels "$p")"
[ "$(delegated "$p")" = "sh full.sh" ] || fail_plan "skipped workflow delegated: $(delegated "$p")"
# A non-skipped fullLocal path in the same diff still promotes full commands.
mkdir -p .github/actions/a && echo y > .github/actions/a/action.yml
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = true ] || fail_plan "non-skip workflow path must be fullLocal"
[ "$(jq -r '.fullLocalMatches | join(",")' <<<"$p")" = .github/actions/a/action.yml ] || fail_plan "non-skip match missing"
[ "$(jq -r '.fullLocalSkipMatches | join(",")' <<<"$p")" = .github/workflows/ci.yml ] || fail_plan "skip match missing in mixed diff"
rm -rf .github
jq 'del(.dod.fullLocalSkipPaths)' .agents/repo.json > .agents/repo.json.tmp && mv .agents/repo.json.tmp .agents/repo.json

# pushGate local always includes dod.commands.
jq '.dod.pushGate = "local"' .agents/repo.json > .agents/repo.json.tmp && mv .agents/repo.json.tmp .agents/repo.json
echo doc > README.md
p=$(plan)
[ "$(jq -r .fullLocal <<<"$p")" = true ] || fail_plan "local repo not fullLocal"
[ "$(commands "$p")" = "sh full.sh" ] || fail_plan "local commands: $(commands "$p")"
[ "$(delegated "$p")" = "" ] || fail_plan "local delegated: $(delegated "$p")"

# No dod.commands and no area gates is no definition of done.
echo '{"repoId":"demo"}' > .agents/repo.json
if plan >/dev/null 2>&1; then fail_plan "accepted repo with no gates"; fi
echo "dod-plan: ok"

# dod-mark.sh enforces the configured plan at stamp time and records results.
mkdir "$tmp/enforce" && cd "$tmp/enforce"
git init -q -b main .
git config user.email t@t && git config user.name t
mkdir -p .agents api .github/workflows
cat > .agents/repo.json <<'JSON'
{
  "repoId": "demo",
  "defaultBranch": "main",
  "dod": {
    "pushGate": "ci",
    "preflight": ["sh pre.sh"],
    "fullLocalPaths": [".github/**"],
    "commands": ["sh full.sh"],
    "ciOnly": ["Mac"],
    "ciCheck": "ci-pass"
  }
}
JSON
echo gates.log > .gitignore
printf 'echo preflight >> gates.log\n' > pre.sh
printf 'echo full >> gates.log\n' > full.sh
git add . && git commit -qm base
git switch -qc topic

# A local pass recorded before committing is reused by dod-mark after the commit
# and stamps HEAD with the recorded passing commands.
echo app > api/app.go
sh "$here/skills/dod/scripts/dod-run.sh"
[ "$(grep -c '^preflight$' gates.log)" = 1 ] || { echo "FAIL: dod-run preflight count" >&2; exit 1; }
grep -q '^full$' gates.log && { echo "FAIL: app change ran full gate" >&2; exit 1; }
git add api/app.go && git commit -qm app
sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null
[ "$(grep -c '^preflight$' gates.log)" = 1 ] || { echo "FAIL: dod-mark reran recorded proof" >&2; exit 1; }
stamp=$(git rev-parse --git-path dod-pass)
[ "$(jq -r .head "$stamp")" = "$(git rev-parse HEAD)" ] || { echo "FAIL: stamp head" >&2; exit 1; }
[ "$(jq -r '.commands[0].label' "$stamp")" = preflight ] || { echo "FAIL: stamp command label" >&2; exit 1; }
expect 0 "git push origin HEAD"

# A workflow change matches fullLocalPaths; dod-mark runs preflight and the full
# command itself and records fullLocal in the stamp.
echo y >> .github/workflows/ci.yml 2>/dev/null || { mkdir -p .github/workflows; echo y > .github/workflows/ci.yml; }
git add .github/workflows/ci.yml && git commit -qm workflow
expect 2 "git push origin HEAD"
sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null
grep -q '^full$' gates.log || { echo "FAIL: workflow change did not run full gate" >&2; exit 1; }
stamp=$(git rev-parse --git-path dod-pass)
[ "$(jq -r .fullLocal "$stamp")" = true ] || { echo "FAIL: stamp fullLocal" >&2; exit 1; }
[ "$(jq -r '.commands | map(.label) | join(",")' "$stamp")" = "preflight,dod.commands" ] || { echo "FAIL: stamp labels" >&2; exit 1; }
expect 0 "git push origin HEAD"

# fullLocalSkipPaths keeps workflow-only changes delegated: dod-mark runs only preflight.
jq '.dod.fullLocalSkipPaths = [".github/workflows/**"]' .agents/repo.json > .agents/repo.json.tmp && mv .agents/repo.json.tmp .agents/repo.json
git add .agents/repo.json && git commit -qm skip-workflows
: > gates.log
echo y >> .github/workflows/ci.yml
git add .github/workflows/ci.yml && git commit -qm hosted-workflow
sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null
grep -q '^full$' gates.log && { echo "FAIL: skipped workflow ran full gate" >&2; exit 1; }
stamp=$(git rev-parse --git-path dod-pass)
[ "$(jq -r .fullLocal "$stamp")" = false ] || { echo "FAIL: skipped workflow fullLocal" >&2; exit 1; }
[ "$(jq -r '.commands | map(.label) | join(",")' "$stamp")" = preflight ] || { echo "FAIL: skipped workflow stamp labels" >&2; exit 1; }
expect 0 "git push origin HEAD"

# A failing preflight refuses to stamp and removes any stale stamp.
printf 'exit 1\n' > pre.sh
git add pre.sh && git commit -qm break-preflight
if sh "$here/skills/dod/scripts/dod-mark.sh" >/dev/null 2>&1; then
  echo "FAIL: dod-mark stamped a failing preflight" >&2
  exit 1
fi
[ ! -f "$(git rev-parse --git-path dod-pass)" ] || { echo "FAIL: failing mark left a stamp" >&2; exit 1; }
expect 2 "git push origin HEAD"
echo "dod-enforce: ok"
