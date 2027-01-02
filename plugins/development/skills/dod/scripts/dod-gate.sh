#!/bin/sh
# PreToolUse hook: block `git push` / `gh pr create` unless HEAD carries a valid dod stamp.
# Active only in repos with .agents/repo.json; never in factory jobs.
input=$(cat)
[ -z "${FACTORY_JOB:-}" ] || exit 0
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|&&)[[:space:]]*(git([[:space:]]+(-C|-c)[[:space:]]+[^[:space:]]+|[[:space:]]+-[^[:space:]]+)*[[:space:]]+push|gh[[:space:]]+pr[[:space:]]+create)([[:space:]]|$)' || exit 0
# Check the repo the command targets: `git -C <dir>`, else the last `cd <dir>`, else the hook's cwd.
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$cwd" ] || cd "$cwd" 2>/dev/null || true
dir=$(printf '%s' "$cmd" | grep -Eo 'git[[:space:]]+-C[[:space:]]+[^[:space:];&|]+' | tail -n1 | sed -E 's/^git[[:space:]]+-C[[:space:]]+//')
[ -n "$dir" ] || dir=$(printf '%s' "$cmd" | grep -Eo '(^|[;&|(])[[:space:]]*cd[[:space:]]+[^[:space:];&|]+' | tail -n1 | sed -E 's/^.*cd[[:space:]]+//')
# shellcheck disable=SC2088 # matching a literal ~ to expand it
case "$dir" in "~") dir=$HOME ;; "~/"*) dir="$HOME/${dir#"~/"}" ;; esac
[ -z "$dir" ] || cd "$dir" 2>/dev/null || true
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$root/.agents/repo.json" ] || exit 0
stamp=$(git rev-parse --git-path dod-pass)
head=$(git rev-parse HEAD)
if [ -f "$stamp" ] &&
  jq -e --arg head "$head" \
    '.ok == true and .head == $head and
     ([.commands[]? | select(.status != "pass")] | length == 0)' "$stamp" >/dev/null 2>&1; then
  exit 0
fi
echo "Blocked: HEAD has not passed the definition of done. Run the dod skill (or its dod-mark.sh), then retry." >&2
exit 2
