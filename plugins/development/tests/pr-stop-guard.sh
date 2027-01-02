#!/usr/bin/env bash
# pr-stop-guard.sh blocks stopping while the branch PR has pending/failing checks or conflicts.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
guard="$here/skills/ship-pr/scripts/pr-stop-guard.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q -b main . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m one
mkdir -p .agents bin
echo '{}' > .agents/repo.json
cat > bin/gh <<'GHSH'
#!/bin/sh
[ -z "${FAKE_GH_FAIL:-}" ] || exit 1
cat "$FAKE_GH_JSON"
GHSH
chmod +x bin/gh
export PATH="$tmp/bin:$PATH"
json="$tmp/pr.json"
export FAKE_GH_JSON="$json"
payload="{\"cwd\":\"$tmp\"}"

run() { printf '%s' "$1" | sh "$guard" 2>&1; }
expect() { # expect <code> <payload> [output pattern]
  local code=0 out
  out=$(run "$2") || code=$?
  [ "$code" = "$1" ] || { echo "FAIL: guard exit $code, want $1: $out" >&2; exit 1; }
  if [ -n "${3:-}" ]; then
    grep -qE "$3" <<<"$out" || { echo "FAIL: guard output missing '$3': $out" >&2; exit 1; }
  fi
}

# Pending check: block and point at the wait script.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"UNKNOWN","mergeStateStatus":"UNKNOWN","statusCheckRollup":[{"__typename":"CheckRun","name":"ci","status":"IN_PROGRESS","conclusion":null}]}
JSON
expect 2 "$payload" 'PR #7 checks are still running.*pr_wait\.sh'

# Failing check: block and name the check.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"UNKNOWN","mergeStateStatus":"UNKNOWN","statusCheckRollup":[{"__typename":"CheckRun","name":"ci-pass","status":"COMPLETED","conclusion":"FAILURE"}]}
JSON
expect 2 "$payload" 'failing checks \(fail:ci-pass\)'

# Failing status context is a failure too.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"MERGEABLE","mergeStateStatus":"CLEAN","statusCheckRollup":[{"__typename":"StatusContext","context":"ci/pass","state":"FAILURE"}]}
JSON
expect 2 "$payload" 'failing checks \(fail:ci/pass\)'

# Merge conflict wins over green checks.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"CONFLICTING","mergeStateStatus":"DIRTY","statusCheckRollup":[{"__typename":"CheckRun","name":"ci","status":"COMPLETED","conclusion":"SUCCESS"}]}
JSON
expect 2 "$payload" 'merge conflicts'

# No checks registered yet is still pending.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"MERGEABLE","mergeStateStatus":"CLEAN","statusCheckRollup":[]}
JSON
expect 2 "$payload" 'no checks reported yet'

# Green and conflict-free is allowed (handoff for review).
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"MERGEABLE","mergeStateStatus":"CLEAN","statusCheckRollup":[{"__typename":"CheckRun","name":"ci","status":"COMPLETED","conclusion":"SUCCESS"},{"__typename":"StatusContext","context":"docs","state":"SUCCESS"}]}
JSON
expect 0 "$payload"

# Merged/closed PRs are done.
cat > "$json" <<'JSON'
{"number":7,"state":"MERGED","mergeable":"UNKNOWN","mergeStateStatus":"UNKNOWN","statusCheckRollup":[]}
JSON
expect 0 "$payload"

# A stop-hook continuation is allowed, so a red PR cannot trap the session in a loop.
cat > "$json" <<'JSON'
{"number":7,"state":"OPEN","mergeable":"UNKNOWN","mergeStateStatus":"UNKNOWN","statusCheckRollup":[{"__typename":"CheckRun","name":"ci","status":"COMPLETED","conclusion":"FAILURE"}]}
JSON
expect 0 "{\"cwd\":\"$tmp\",\"stop_hook_active\":true}"

# Factory jobs and repos without config are outside this guard.
if printf '%s' "$payload" | FACTORY_JOB=1 sh "$guard" >/dev/null 2>&1; then :; else
  echo "FAIL: guard blocked in FACTORY_JOB" >&2; exit 1
fi
mv .agents/repo.json repo.json
expect 0 "$payload"
mv repo.json .agents/repo.json

# No PR for the branch (gh fails) is allowed.
export FAKE_GH_FAIL=1
expect 0 "$payload"
unset FAKE_GH_FAIL

echo "pr-stop-guard: ok"
