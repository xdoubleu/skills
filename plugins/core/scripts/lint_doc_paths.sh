#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2154 # config_arg and config are shared with config.sh
# Fail when a doc names a repo path in backticks that does not exist.
# Checks files matched by the config's "pathCheck" globs (default: none).
# A backticked token is a path when it has no spaces, wildcards, URLs or
# placeholders (<>$), and either starts with a top-level repo dir or ends in a
# known extension ("pathExtensions"). {a,b} groups are expanded. A path exists
# when it is relative to the repo root or the doc, git-ignored (either way), or a suffix of
# a repo file (subtree-relative). Bare names (no "/") are checked only with
# "pathBareNames": true. Skipped: fenced code blocks, lines ending in the
# `<!-- historical -->` marker, "- Affects (historical):" lines, "pathIgnore".
# Usage: lint_doc_paths.sh [--config FILE] [FILE...]
set -euo pipefail

config_arg="" # read by config.sh
files=()
while [ $# -gt 0 ]; do
  case "$1" in
    --config) config_arg="$2"; shift 2 ;;
    *) files+=("$1"); shift ;;
  esac
done

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
cd "$root"
# shellcheck source=config.sh
. "$(dirname "${BASH_SOURCE[0]}")/config.sh"

globs=$(jq -r '.pathCheck[]? ' "$config")
[ -n "$globs" ] || exit 0
ignore=$(jq -r '.pathIgnore[]? ' "$config")
exts=$(jq -r '(.pathExtensions // ["md","sh","go","json","yml","yaml","toml","js","ts","tsx","sql","nix","py","html","css","txt"])[]' "$config")
bare=$(jq -r '.pathBareNames // false' "$config")

all=$(git ls-files --cached --others --exclude-standard 2>/dev/null || find . -type f | sed 's|^\./||')
tops=$(sed -n 's|^\([^/]*\)/.*|\1|p' <<< "$all" | sort -u)

if [ ${#files[@]} -eq 0 ]; then
  while IFS= read -r f; do files+=("$f"); done <<< "$all"
fi

# Expand the first {a,b} group recursively; prints one path per line.
expand() {
  local s=$1
  if [[ $s =~ ^([^{]*)\{([^{}]*)\}(.*)$ ]]; then
    local pre=${BASH_REMATCH[1]} alts=${BASH_REMATCH[2]} post=${BASH_REMATCH[3]} a
    local IFS=,
    for a in $alts; do expand "$pre$a$post"; done
  else
    printf '%s\n' "$s"
  fi
}

exists() { # path, doc
  [ -e "$1" ] || [ -e "$(dirname "$2")/$1" ] && return 0
  git check-ignore -q -- "$1" 2>/dev/null && return 0
  git check-ignore -q -- "$(dirname "$2")/$1" 2>/dev/null && return 0
  local p=${1%/}
  grep -qF -- "/$p" <<< "$all" && return 0
  grep -q -- "^$(printf '%s' "$p" | sed 's/[][\.^$*+?(){}|/]/\\&/g')" <<< "$all" && return 0
  return 1
}

checkable() {
  local p=$1 top=${1%%/*} base=${1##*/}
  if [[ $p == */* ]]; then
    grep -qxF -- "$top" <<< "$tops" && return 0
  elif [ "$bare" != true ]; then
    return 1
  fi
  [[ $base == *.* ]] && grep -qxF -- "${base##*.}" <<< "$exts" && return 0
  return 1
}

fail=0
for f in "${files[@]}"; do
  f=${f#"$root"/}
  [ -f "$f" ] || continue
  match=0
  while IFS= read -r g; do
    # shellcheck disable=SC2254
    case "$f" in $g) match=1; break ;; esac
  done <<< "$globs"
  [ $match -eq 1 ] || continue
  while IFS= read -r tok; do
    case "$tok" in *://*|*[\<\>\$\*\ ]*|/*|~*) continue ;; esac
    while IFS= read -r p; do
      p=${p%%#*}; p=${p#./}
      [ -n "$p" ] || continue
      if [ -n "$ignore" ] && { grep -qxF -- "$p" <<< "$ignore" || grep -qxF -- "$tok" <<< "$ignore"; }; then continue; fi
      checkable "$p" || continue
      exists "$p" "$f" || { echo "doc-budgets: $f references missing path $p" >&2; fail=1; }
    done < <(expand "$tok")
  done < <(awk '
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    /<!-- *historical *-->[ \t]*$/ { next }
    /^[ \t]*[-*] +Affects \(historical\):/ { next }
    { print }' "$f" | grep -o '`[^`]*`' | tr -d '`' | sort -u | grep -E '/|\.' || true)
done
exit $fail
