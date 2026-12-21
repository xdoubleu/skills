#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2154 # config_arg and config are shared with config.sh
# Enforce the doc-budgets config: per-file line/word budgets, banned files,
# unique numbered files, the added-comment-block limit and doc pointers in
# code comments.
# Usage: lint_docs.sh [--config FILE] [FILE...]
# With no FILEs, checks every tracked or untracked (not ignored) file.
# Run from (or with CWD inside) the consuming repo. Exit 1 on any violation.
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

all=$(git ls-files --cached --others --exclude-standard 2>/dev/null || find . -type f | sed 's|^\./||')
if [ ${#files[@]} -eq 0 ]; then
  while IFS= read -r f; do files+=("$f"); done <<< "$all"
fi

fail=0
matches_any() { # file, newline-separated globs
  local g
  while IFS= read -r g; do
    [ -n "$g" ] || continue
    # shellcheck disable=SC2254
    case "$1" in $g) return 0 ;; esac
  done <<< "$2"
  return 1
}

for f in "${files[@]}"; do
  f=${f#"$root"/}
  [ -f "$f" ] || continue
  # First matching budget wins (most specific entries go first in the config).
  # "-" marks an unset limit (an empty tab field would collapse in read).
  maxl=""; maxw=""; matched=0
  while IFS=$'\t' read -r glob ml mw; do
    # shellcheck disable=SC2254
    case "$f" in $glob) matched=1; maxl=$ml; maxw=$mw; break ;; esac
  done < <(jq -r '.budgets[]? | [.glob, (.maxLines // "-"), (.maxWords // "-")] | @tsv' "$config")
  [ $matched -eq 1 ] || continue
  if [ "$maxl" != "-" ]; then
    lines=$(wc -l < "$f" | tr -d ' ')
    if [ "$lines" -gt "$maxl" ]; then
      echo "doc-budgets: $f has $lines lines, budget is $maxl" >&2
      fail=1
    fi
  fi
  if [ "$maxw" != "-" ]; then
    words=$(wc -w < "$f" | tr -d ' ')
    if [ "$words" -gt "$maxw" ]; then
      echo "doc-budgets: $f has $words words, budget is $maxw" >&2
      fail=1
    fi
  fi
done

# Banned files: a glob that must match nothing, with the reason to print.
while IFS=$'\t' read -r glob msg; do
  [ -n "$glob" ] || continue
  for f in "${files[@]}"; do
    f=${f#"$root"/}
    [ -f "$f" ] || continue
    # shellcheck disable=SC2254
    case "$f" in $glob) echo "doc-budgets: $f is banned: $msg" >&2; fail=1 ;; esac
  done
done < <(jq -r '.bannedFiles[]? | [.glob, (.message // "banned by doc-budgets config")] | @tsv' "$config")

# Unique numbered files: two files matching a glob must not share the first
# digit run of their basename (duplicate ADR numbers). Scans the whole repo
# when a checked file matches, so the hook sees clashes with other files.
while IFS= read -r glob; do
  [ -n "$glob" ] || continue
  hit=0
  for f in "${files[@]}"; do
    # shellcheck disable=SC2254
    case "${f#"$root"/}" in $glob) hit=1 ;; esac
  done
  [ $hit -eq 1 ] || continue
  dups=$(while IFS= read -r f; do
    [ -f "$f" ] || continue
    # shellcheck disable=SC2254
    case "$f" in $glob)
      n=$(basename "$f" | grep -oE '[0-9]+' | head -1 || true)
      [ -n "$n" ] && printf '%s\t%s\n' "$((10#$n))" "$f" ;;
    esac
  done <<< "$all" | awk -F'\t' '{ g[$1] = g[$1] (g[$1] ? ", " : "") $2; c[$1]++ } END { for (n in c) if (c[n] > 1) print n ": " g[n] }')
  if [ -n "$dups" ]; then
    while IFS= read -r d; do echo "doc-budgets: duplicate number $d" >&2; done <<< "$dups"
    fail=1
  fi
done < <(jq -r '.uniqueNumbered[]?' "$config")

# Added-comment-block limit: only lines added against BASE_REF (default
# origin/main) plus untracked files count, so existing code never fails.
# BASE_REF=HEAD limits it to uncommitted changes.
cmax=$(jq -r '.commentBlocks.maxLines // empty' "$config")
if [ -n "$cmax" ]; then
  cglobs=$(jq -r '.commentBlocks.globs[]?' "$config")
  base=${BASE_REF:-origin/main}
  if git rev-parse --verify -q "$base^{commit}" >/dev/null 2>&1; then
    for f in "${files[@]}"; do
      f=${f#"$root"/}
      [ -f "$f" ] || continue
      matches_any "$f" "$cglobs" || continue
      if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
        added=$(git diff -U0 "$base" -- "$f" | awk '
          /^@@/ { split($3, a, ","); n = substr(a[1], 2) + 0; next }
          /^\+\+\+/ { next }
          /^\+/ { print n "\t" substr($0, 2); n++ }')
      else
        added=$(awk '{ print NR "\t" $0 }' "$f")
      fi
      [ -n "$added" ] || continue
      long=$(awk -F'\t' -v max="$cmax" '
        { t = $2; sub(/^[ \t]+/, "", t)
          c = (t ~ /^\/\// || (t ~ /^#/ && t !~ /^#!/))
          if (c && run > 0 && $1 == last + 1) run++; else run = c ? 1 : 0
          last = $1
          if (c && run == max + 1) print $1 - max }' <<< "$added")
      while IFS= read -r l; do
        [ -n "$l" ] || continue
        echo "doc-budgets: $f:$l adds a comment block longer than $cmax lines" >&2
        fail=1
      done <<< "$long"
    done
  fi
fi

# Doc pointers in code comments: a comment never sends the reader to a doc
# (a docs/...md path or an ADR number); it states the constraint itself.
if [ "$(jq -r '.commentDocRefs // false | type' "$config")" = object ]; then
  rexcl=$(jq -r '.commentDocRefs.exclude[]?' "$config")
  for f in "${files[@]}"; do
    f=${f#"$root"/}
    [ -f "$f" ] || continue
    matches_any "$f" "$rexcl" && continue
    grep -qIE 'docs/|adr-[0-9]' "$f" 2>/dev/null || continue
    hits=$(awk '
      match($0, /(^|[ \t])(\/\/|#|\/\*|\*|--|<!--)( |$)/) {
        if (substr($0, RSTART) ~ /^[ \t]*#!/) next
        c = substr($0, RSTART + RLENGTH)
        if (c ~ /(^|[^\/A-Za-z0-9._-])docs\/[^ )]*\.md/ || c ~ /adr-[0-9][0-9][0-9][0-9]/) print NR
      }' "$f")
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      echo "doc-budgets: $f:$l: a comment points at a doc; state the constraint instead" >&2
      fail=1
    done <<< "$hits"
  done
fi
exit $fail
