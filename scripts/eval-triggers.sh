#!/usr/bin/env bash
# Trigger-accuracy check: for each prompt in evals/triggers.json, ask a model which skill
# (or none) the descriptions select, and compare with the expectation. Needs the `claude`
# CLI and a model; not part of `make check`. Exits 1 when any case is wrong.
#
# Usage: eval-triggers.sh [--model <model> [--effort <level>]] [--jobs <n>]
# Without --model it climbs evals/ladder.txt: every prompt runs on the cheapest step, and
# only the wrong ones are retried on the next. Exits 1 when a prompt is wrong on every
# step, 2 when claude itself failed (such as a usage limit).
set -euo pipefail

model='' effort=low jobs=8
while [ $# -gt 0 ]; do
  case "$1" in
    --model) model=${2:?--model needs a value}; shift 2 ;;
    --effort) effort=${2:?--effort needs a value}; shift 2 ;;
    --jobs) jobs=${2:?--jobs needs a value}; shift 2 ;;
    *) echo "usage: $0 [--model <model> [--effort <level>]] [--jobs <n>]" >&2; exit 2 ;;
  esac
done
cd "$(dirname "$0")/.."

catalog=$(for f in plugins/*/skills/*/SKILL.md; do
  printf -- '- %s: %s\n' "$(basename "$(dirname "$f")")" "$(sed -n 's/^description:[[:space:]]*//p' "$f")"
done)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# check <skill> <should|should_not> <prompt>: when the answer is wrong, prints the case
# and the answer as one tab-separated line.
check() {
  local skill=$1 kind=$2 prompt=$3 answer
  # Without the user's own plugins, tools and MCP servers: they cost tokens and sway the answer.
  local bare=(--setting-sources "" --tools "" --strict-mcp-config --disable-slash-commands
    --no-session-persistence --system-prompt "You route user requests to skills.")
  answer=$(claude -p --model "$model" --effort "$effort" "${bare[@]}" "Skills available:
$catalog

User request: $prompt

Which single skill, if any, applies? Reply with only the skill name, or none." < /dev/null | tr -d '[:space:]`' | tail -n1) \
    || { echo "claude failed: $answer" >&2; return 255; } # 255 makes xargs stop
  answer=${answer##*:}
  case "$kind:$answer" in
    should:"$skill") ;;
    should_not:"$skill" | should:*) printf '%s\t%s\t%s\t%s\n' "$skill" "$kind" "$prompt" "$answer" ;;
  esac
}
export -f check
export catalog model effort

# step: run the cases in $tmp/cases on $model/$effort; the wrong ones become the new cases.
step() {
  local total wrong
  total=$(wc -l < "$tmp/cases" | tr -d ' ')
  # shellcheck disable=SC2016 # expanded by the inner bash
  cut -f1-3 "$tmp/cases" | tr '\t\n' '\0\0' \
    | xargs -0 -n3 -P "$jobs" bash -c 'set -o pipefail; check "$@"' _ > "$tmp/unsorted" || { echo "stopped: this is not a result" >&2; exit 2; }
  sort "$tmp/unsorted" > "$tmp/wrong"
  wrong=$(wc -l < "$tmp/wrong" | tr -d ' ')
  echo "$model $effort: $((total - wrong))/$total trigger cases correct"
  sed 's/^/   /' "$tmp/wrong"
  mv "$tmp/wrong" "$tmp/cases"
}

jq -r 'to_entries[] | .key as $s | .value | to_entries[] | .key as $k | .value[] | [$s, $k, .] | @tsv' evals/triggers.json > "$tmp/cases"
if [ -n "$model" ]; then
  step
else
  while read -r model effort <&3; do
    [ -s "$tmp/cases" ] || break
    step
  done 3< evals/ladder.txt
fi
[ ! -s "$tmp/cases" ]
