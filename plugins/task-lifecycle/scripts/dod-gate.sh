#!/bin/sh
# PreToolUse hook: block `git push` / `gh pr create` unless HEAD carries a dod stamp.
# Active only in repos with .agents/repo.json (or the legacy .claude/repo.config.json); never in factory jobs.
input=$(cat)
[ -z "${FACTORY_JOB:-}" ] || exit 0
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|&&)[[:space:]]*(git([[:space:]]+(-C|-c)[[:space:]]+[^[:space:]]+|[[:space:]]+-[^[:space:]]+)*[[:space:]]+push|gh[[:space:]]+pr[[:space:]]+create)([[:space:]]|$)' || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$root/.agents/repo.json" ] || [ -f "$root/.claude/repo.config.json" ] || exit 0
stamp=$(git rev-parse --git-path dod-pass)
if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$(git rev-parse HEAD)" ]; then
  exit 0
fi
echo "Blocked: HEAD has not passed the definition of done. Run the dod skill (every gate for the changed areas), then retry." >&2
exit 2
