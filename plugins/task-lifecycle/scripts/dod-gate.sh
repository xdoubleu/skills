#!/bin/sh
# PreToolUse hook: block `git push` / `gh pr create` unless HEAD carries a dod stamp.
# Active only in repos with .agents/repo.json (or the legacy .claude/repo.config.json); never in factory jobs.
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
[ -f "$root/.agents/repo.json" ] || [ -f "$root/.claude/repo.config.json" ] || exit 0
stamp=$(git rev-parse --git-path dod-pass)
if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$(git rev-parse HEAD)" ]; then
  exit 0
fi
echo "Blocked: HEAD has not passed the definition of done. Run the dod skill (every gate for the changed areas), then retry." >&2
exit 2
