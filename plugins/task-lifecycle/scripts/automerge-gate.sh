#!/bin/sh
# PreToolUse hook: block `gh pr merge` (armed or immediate) when the repo config sets "autoMerge": "never".
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
printf '%s' "$cmd" | grep -Eq '(^|[;&|(]|&&)[[:space:]]*gh([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+pr[[:space:]]+merge([[:space:]]|$)' || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
for f in "$root/.agents/repo.json" "$root/.claude/repo.config.json"; do
  [ -f "$f" ] || continue
  [ "$(jq -r '.autoMerge // empty' "$f" 2>/dev/null)" = never ] || exit 0
  echo "Blocked: this repo sets autoMerge \"never\". Leave the PR open for the owner's review; do not arm auto-merge or merge it." >&2
  exit 2
done
exit 0
