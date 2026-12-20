#!/usr/bin/env bash
# repo-config.sh [key.path ...]: print the repo's .agents/repo.json after checking
# that every given key is set; otherwise print why to stderr and exit 1.
# Outside a git repo (a multi-repo workspace folder), it looks at the child repos
# and uses the one whose config has every given key; the output then carries
# "_root", the repo's path, so the caller can cd there.
set -euo pipefail

has_keys() {
  local f=$1 key
  jq empty "$f" 2>/dev/null || return 2
  for key in "${@:2}"; do
    jq -e --arg k "$key" 'getpath($k | split(".")) != null' "$f" >/dev/null || { echo "$key"; return 1; }
  done
}

if root=$(git rev-parse --show-toplevel 2>/dev/null); then
  f="$root/.agents/repo.json"
  [ -f "$f" ] || { echo "repo.json: not found" >&2; exit 1; }
  rc=0; missing=$(has_keys "$f" "$@") || rc=$?
  [ "$rc" -eq 2 ] && { echo "repo.json: invalid JSON" >&2; exit 1; }
  [ "$rc" -eq 1 ] && { echo "repo.json: missing key \"$missing\"" >&2; exit 1; }
  cat "$f"
  exit 0
fi

matches=()
for f in "$PWD"/*/.agents/repo.json; do
  [ -f "$f" ] || continue
  has_keys "$f" "$@" >/dev/null && matches+=("$f")
done
case ${#matches[@]} in
  0) echo "repo.json: not found" >&2; exit 1 ;;
  1) r=$(dirname "$(dirname "${matches[0]}")")
     jq --arg r "$r" '. + {_root: $r}' "${matches[0]}" ;;
  *) names=$(for m in "${matches[@]}"; do basename "$(dirname "$(dirname "$m")")"; done | paste -sd, -)
     echo "repo.json: ambiguous ($names); cd into one" >&2; exit 1 ;;
esac
