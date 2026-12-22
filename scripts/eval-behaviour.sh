#!/usr/bin/env bash
# Behaviour evals: runs plugins/core/evals/ with and without the plugin through
# `claude plugin eval`. Needs the `claude` CLI and a model; not part of `make check`.
#
# Usage: eval-behaviour.sh [--effort <level>] [claude plugin eval options]
#   e.g. eval-behaviour.sh --model claude-haiku-5-5 --effort low --runs 5 --case 'git-cleanup-*'
# CASES="a b" runs only those cases. To find the cheapest model per case: eval-ladder.sh.
#
# It evaluates a temporary copy, so that:
# - the SessionStart hook, which runs git-cleanup itself, can't do the skill's work first;
# - SKILL_FILE=<path> can stand in for a skill's SKILL.md (matched on its `name:`), to
#   test whether an instruction is still needed.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --effort) export CLAUDE_CODE_EFFORT_LEVEL=${2:?--effort needs a value}; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R "$root/plugins/core" "$tmp/core"
jq 'del(.hooks.SessionStart)' "$root/plugins/core/hooks/hooks.json" > "$tmp/core/hooks/hooks.json"
if [ -n "${SKILL_FILE:-}" ]; then
  name=$(sed -n 's/^name:[[:space:]]*//p' "$SKILL_FILE" | head -n1)
  [ -n "$name" ] && [ -d "$tmp/core/skills/$name" ] || { echo "SKILL_FILE names no core skill: '$name'" >&2; exit 2; }
  cp "$SKILL_FILE" "$tmp/core/skills/$name/SKILL.md"
fi
mv "$tmp/core/evals/bin" "$tmp/bin"
if [ -n "${CASES:-}" ]; then
  for name in $CASES; do
    [ -d "$tmp/core/evals/$name" ] || { echo "no such case: $name" >&2; exit 2; }
  done
  for dir in "$tmp"/core/evals/*/; do
    case " $CASES " in *" $(basename "$dir") "*) ;; *) rm -r "$dir" ;; esac
  done
fi
out="$root/eval-results/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$out"
PATH="$tmp/bin:$PATH" claude plugin eval "$tmp/core" --trust-plugin --scaffold \
  --allow-tools Bash Write Edit --no-publish --output-dir "$out" ${args[@]+"${args[@]}"}
