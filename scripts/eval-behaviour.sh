#!/usr/bin/env bash
# Behaviour evals: runs one plugin's evals/ with and without the plugin through
# `claude plugin eval`. Needs the `claude` CLI and a model; not part of `make check`.
#
# Usage: PLUGIN=<name> eval-behaviour.sh [--effort <level>] [claude plugin eval options]
#   e.g. PLUGIN=development eval-behaviour.sh --model claude-haiku-5-5 --effort low --runs 5 --case 'git-cleanup-*'
# PLUGIN selects the plugin. Without it, --case <glob>, CASES="a b" or
# SKILL_FILE=<path> locates the plugin that owns the case/skill.
# CASES="a b" runs only those cases. To find the cheapest model per case: eval-ladder.sh.
#
# It evaluates a temporary copy, so that:
# - the SessionStart hook, which runs git-cleanup itself, can't do the skill's work first;
# - SKILL_FILE=<path> can stand in for a skill's SKILL.md (matched on its `name:`), to
#   test whether an instruction is still needed.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
args=()
case_globs=()
while [ $# -gt 0 ]; do
  case "$1" in
    --effort) export CLAUDE_CODE_EFFORT_LEVEL=${2:?--effort needs a value}; shift 2 ;;
    --case) case_globs+=("${2:?--case needs a value}"); args+=("$1" "$2"); shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done

plugin=${PLUGIN:-}
plugin_of_case() {
  local name=$1 f
  for f in "$root"/plugins/*/evals/"$name"/case.yaml; do
    [ -f "$f" ] || continue
    basename "$(dirname "$(dirname "$(dirname "$f")")")"
    return 0
  done
  return 1
}
need_same_plugin() {
  local found=$1
  if [ -z "$plugin" ]; then plugin=$found
  elif [ "$plugin" != "$found" ]; then
    echo "cases/skills span plugins '$plugin' and '$found'; set PLUGIN= or one plugin at a time" >&2
    exit 2
  fi
}

if [ -z "$plugin" ] && [ -n "${SKILL_FILE:-}" ]; then
  name=$(sed -n 's/^name:[[:space:]]*//p' "$SKILL_FILE" | head -n1)
  for f in "$root"/plugins/*/skills/"$name"/SKILL.md; do
    [ -f "$f" ] || continue
    need_same_plugin "$(basename "$(dirname "$(dirname "$(dirname "$f")")")")"
  done
  [ -n "$plugin" ] || { echo "SKILL_FILE names no plugin skill: '$name'" >&2; exit 2; }
fi
if [ -z "$plugin" ] && [ -n "${CASES:-}" ]; then
  for c in $CASES; do
    found=$(plugin_of_case "$c") || { echo "no such case: $c" >&2; exit 2; }
    need_same_plugin "$found"
  done
fi
if [ -z "$plugin" ] && [ "${#case_globs[@]}" -gt 0 ]; then
  for f in "$root"/plugins/*/evals/*/case.yaml; do
    [ -f "$f" ] || continue
    c=$(basename "$(dirname "$f")")
    matched=false
    for g in "${case_globs[@]}"; do
      # shellcheck disable=SC2254 # --case is a glob
      case "$c" in $g) matched=true ;; esac
    done
    [ "$matched" = true ] || continue
    need_same_plugin "$(basename "$(dirname "$(dirname "$(dirname "$f")")")")"
  done
  [ -n "$plugin" ] || { echo "no cases match --case ${case_globs[*]}" >&2; exit 2; }
fi
if [ -z "$plugin" ]; then
  names=$(for d in "$root"/plugins/*/; do [ -d "$d/evals" ] && basename "$d"; done | xargs)
  echo "set PLUGIN=<name> or --case <glob>; plugins with evals: $names" >&2
  exit 2
fi
[ -d "$root/plugins/$plugin" ] || { echo "no such plugin: $plugin" >&2; exit 2; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R "$root/plugins/$plugin" "$tmp/$plugin"
if [ -f "$tmp/$plugin/hooks/hooks.json" ]; then
  jq 'del(.hooks.SessionStart)' "$root/plugins/$plugin/hooks/hooks.json" > "$tmp/$plugin/hooks/hooks.json"
fi
if [ -n "${SKILL_FILE:-}" ]; then
  name=$(sed -n 's/^name:[[:space:]]*//p' "$SKILL_FILE" | head -n1)
  [ -n "$name" ] && [ -d "$tmp/$plugin/skills/$name" ] || { echo "SKILL_FILE names no $plugin skill: '$name'" >&2; exit 2; }
  cp "$SKILL_FILE" "$tmp/$plugin/skills/$name/SKILL.md"
fi
if [ -d "$tmp/$plugin/evals/bin" ]; then mv "$tmp/$plugin/evals/bin" "$tmp/bin"; fi
if [ -n "${CASES:-}" ] || [ "${#case_globs[@]}" -gt 0 ]; then
  for dir in "$tmp/$plugin"/evals/*/; do
    [ -d "$dir" ] || continue
    c=$(basename "$dir")
    keep=false
    if [ -n "${CASES:-}" ]; then
      case " $CASES " in *" $c "*) keep=true ;; esac
    fi
    for g in ${case_globs[@]+"${case_globs[@]}"}; do
      # shellcheck disable=SC2254 # --case is a glob
      case "$c" in $g) keep=true ;; esac
    done
    [ "$keep" = true ] || rm -r "$dir"
  done
fi
out="$root/eval-results/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$out"
PATH="$tmp/bin:$PATH" claude plugin eval "$tmp/$plugin" --trust-plugin --scaffold \
  --allow-tools Bash Write Edit --no-publish --output-dir "$out" ${args[@]+"${args[@]}"}
