#!/usr/bin/env bash
# Finds the cheapest model and effort at which each behaviour case passes: starts every
# case on the first step of evals/ladder.txt and retries only the failures on the next.
# A case passes a step when all its runs reach the right outcome, with or without the skill:
# indicators such as used-skill are only shown in brackets. Exits 1 when a case passes no step,
# 2 when a run broke for another reason (such as a usage limit).
#
# Usage: eval-ladder.sh [--runs <n>] [--jobs <n>] [case ...]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
runs=3 jobs=6 pending=""
while [ $# -gt 0 ]; do
  case "$1" in
    --runs) runs=${2:?--runs needs a value}; shift 2 ;;
    --jobs) jobs=${2:?--jobs needs a value}; shift 2 ;;
    -*) echo "usage: $0 [--runs <n>] [--jobs <n>] [case ...]" >&2; exit 2 ;;
    *) pending="$pending $1"; shift ;;
  esac
done
if [ -z "$pending" ]; then
  for f in "$root"/plugins/*/evals/*/case.yaml; do
    [ -f "$f" ] || continue
    pending="$pending $(basename "$(dirname "$f")")"
  done
fi
plugin_of_case() {
  local name=$1 f
  for f in "$root"/plugins/*/evals/"$name"/case.yaml; do
    [ -f "$f" ] || continue
    basename "$(dirname "$(dirname "$(dirname "$f")")")"
    return 0
  done
  return 0
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
while read -r model effort <&3; do
  [ -n "$pending" ] || break
  echo "== $model $effort:$pending" >&2
  plugins=""
  for name in $pending; do
    p=$(plugin_of_case "$name")
    case " $plugins " in *" $p "*) ;; *) plugins="$plugins $p" ;; esac
  done
  : > "$tmp/log"
  for plugin in $plugins; do
    group=""
    for name in $pending; do
      [ "$(plugin_of_case "$name")" = "$plugin" ] && group="$group $name"
    done
    group=${group# }
    # Exit 1 only means that a case failed; without a result file the run itself broke.
    CASES="$group" "$root/scripts/eval-behaviour.sh" --model "$model" --effort "$effort" \
      --ablation none --runs "$runs" -j "$jobs" --threshold 0 --json "$tmp/r-$plugin.json" \
      > "$tmp/log-$plugin" 2>&1 < /dev/null || true
    cat "$tmp/log-$plugin" >> "$tmp/log"
  done
  rm -f "$tmp/r.json"
  for plugin in $plugins; do
    [ -f "$tmp/r-$plugin.json" ] || { cat "$tmp/log" >&2; exit 2; }
  done
  # shellcheck disable=SC2016 # jq expressions, not shell expansion
  jq -s '{partial: any(.[]; .partial == true), cases: (map(.cases[]?))}' "$tmp"/r-*.json > "$tmp/r.json"
  jq -e '.partial == false' "$tmp/r.json" > /dev/null 2>&1 || { cat "$tmp/log" >&2; exit 2; }
  # An error such as a usage limit says nothing about the case; running out of turns or time does.
  broken=$(jq -r '[.cases[].arms.with[].error // empty | select(test("limit|credit|auth|scaffold|API Error"; "i"))] | first // empty' "$tmp/r.json")
  [ -z "$broken" ] || { echo "stopped, this is not a result: $broken" >&2; exit 2; }
  # case, passed runs, runs, cost, failed graders (indicators such as ran-script in brackets)
  # (a single-arm result does not mark indicators, so read them from the grader's config)
  jq -r '.cases[] | .arms.with as $r
    | [.graders[] | select(.config.arm == "with-only") | .name] as $ind | [.name,
      ([$r[] | select(.error == null and all(.graders[]; .passed or (.name | IN($ind[]))))] | length), ($r | length),
      ([$r[].costUsd] | add * 100 | round / 100),
      ([$r[] | (.error // empty | "error: \(.)"), (.graders[] | select(.passed | not)
        | if (.name | IN($ind[])) then "(\(.name))" else .name end)] | group_by(.) | map("\(.[0]) x\(length)") | join(", "))]
    | @tsv' "$tmp/r.json" > "$tmp/step.tsv"
  pending=""
  while IFS=$'\t' read -r name ok n cost failed; do
    printf '   %-28s %s/%s  $%s  %s\n' "$name" "$ok" "$n" "$cost" "$failed" >&2
    if [ "$ok" = "$n" ]; then
      printf '%s\t%s %s\n' "$name" "$model" "$effort" >> "$tmp/done.tsv"
    else
      pending="$pending $name"
    fi
  done < "$tmp/step.tsv"
done 3< "$root/evals/ladder.txt"

echo
echo "Cheapest passing step:"
for name in $pending; do printf '%s\tNONE\n' "$name" >> "$tmp/done.tsv"; done
sort "$tmp/done.tsv" | column -t -s "$(printf '\t')"
[ -z "$pending" ]
