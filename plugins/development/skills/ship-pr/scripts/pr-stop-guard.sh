#!/bin/sh
# Stop hook: block ending a turn while the branch's open PR has pending or
# failing checks, or merge conflicts. Active only in repos with
# .agents/repo.json; never in factory jobs or on a stop-hook continuation.
input=$(cat)
[ -z "${FACTORY_JOB:-}" ] || exit 0
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = true ] && exit 0
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$cwd" ] || cd "$cwd" 2>/dev/null || true
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$root/.agents/repo.json" ] || exit 0
cd "$root" || exit 0
command -v gh >/dev/null 2>&1 || exit 0
pr=$(gh pr view --json number,state,mergeable,mergeStateStatus,statusCheckRollup 2>/dev/null </dev/null) || exit 0
state=$(printf '%s' "$pr" | jq -r '.state // empty' 2>/dev/null) || exit 0
[ "$state" = OPEN ] || exit 0
number=$(printf '%s' "$pr" | jq -r '.number // empty' 2>/dev/null)
mergeable=$(printf '%s' "$pr" | jq -r '.mergeable // empty' 2>/dev/null)
mergestate=$(printf '%s' "$pr" | jq -r '.mergeStateStatus // empty' 2>/dev/null)
if [ "$mergeable" = CONFLICTING ] || [ "$mergestate" = DIRTY ]; then
  echo "Blocked: PR #$number has merge conflicts. Rebase on the default branch, resolve them, rerun dod and push, then wait for CI with ship-pr's scripts/pr_wait.sh." >&2
  exit 2
fi
# statusCheckRollup mixes CheckRun (status/conclusion) and StatusContext (state).
bad=$(printf '%s' "$pr" | jq -r '
  [ .statusCheckRollup[]? |
    if .__typename == "StatusContext" then
      (if (.state // "") == "FAILURE" or (.state // "") == "ERROR" then "fail:\(.context)"
       elif (.state // "") == "PENDING" or (.state // "") == "EXPECTED" then "pending:\(.context)"
       else empty end)
    else
      (if (.conclusion // "") | test("^(FAILURE|TIMED_OUT|CANCELLED|ACTION_REQUIRED|STARTUP_FAILURE)$") then "fail:\(.name)"
       elif (.status // "COMPLETED") != "COMPLETED" then "pending:\(.name)"
       elif (.conclusion // "") == "" then "pending:\(.name)"
       else empty end)
    end ] | join(" ")' 2>/dev/null)
count=$(printf '%s' "$pr" | jq -r '.statusCheckRollup | length' 2>/dev/null)
if printf '%s' "$bad" | grep -q 'fail:'; then
  echo "Blocked: PR #$number has failing checks ($bad). Read the failed job log, fix it, rerun dod and push, then wait for CI with ship-pr's scripts/pr_wait.sh." >&2
  exit 2
fi
if [ -n "$bad" ]; then
  echo "Blocked: PR #$number checks are still running ($bad). Wait with ship-pr's scripts/pr_wait.sh in the foreground before finishing." >&2
  exit 2
fi
if [ "${count:-0}" -eq 0 ] 2>/dev/null; then
  echo "Blocked: PR #$number has no checks reported yet. Wait with ship-pr's scripts/pr_wait.sh in the foreground before finishing." >&2
  exit 2
fi
exit 0
