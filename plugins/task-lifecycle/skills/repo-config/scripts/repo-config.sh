#!/bin/sh
# repo-config.sh [key.path ...]: print the repo's .agents/repo.json after checking
# that every given key is set; otherwise print why to stderr and exit 1.
# Outside a git repo (a multi-repo workspace folder), it looks at the child repos
# and uses the one whose config has every given key; the output then carries
# "_root", the repo's path, so the caller can cd there.
set -eu

# missing_key FILE KEY...: print the first key FILE lacks; exit 2 if not JSON.
missing_key() {
  f=$1; shift
  jq empty "$f" 2>/dev/null || return 2
  for key in "$@"; do
    jq -e --arg k "$key" 'getpath($k | split(".")) != null' "$f" >/dev/null || { echo "$key"; return 0; }
  done
}

if root=$(git rev-parse --show-toplevel 2>/dev/null); then
  f="$root/.agents/repo.json"
  [ -f "$f" ] || { echo "repo.json: not found" >&2; exit 1; }
  missing=$(missing_key "$f" "$@") || { echo "repo.json: invalid JSON" >&2; exit 1; }
  [ -z "$missing" ] || { echo "repo.json: missing key \"$missing\"" >&2; exit 1; }
  cat "$f"
  exit 0
fi

match=""; names=""; n=0
for f in "$PWD"/*/.agents/repo.json; do
  [ -f "$f" ] || continue
  missing=$(missing_key "$f" "$@") || continue
  [ -z "$missing" ] || continue
  r=$(dirname "$(dirname "$f")")
  match=$f; n=$((n + 1)); names="${names:+$names,}$(basename "$r")"
done
case $n in
  0) echo "repo.json: not found" >&2; exit 1 ;;
  1) jq --arg r "$(dirname "$(dirname "$match")")" '. + {_root: $r}' "$match" ;;
  *) echo "repo.json: ambiguous ($names); cd into one" >&2; exit 1 ;;
esac
