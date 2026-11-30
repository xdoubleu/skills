#!/usr/bin/env bash
# Trigger-accuracy check: for each prompt in evals/triggers.json, ask a model which skill
# (or none) the descriptions select, and compare with the expectation. Needs the `claude`
# CLI and a model; not part of `make check`. Exits 1 when any case is wrong.
set -euo pipefail
cd "$(dirname "$0")/.."

catalog=$(for f in plugins/*/skills/*/SKILL.md; do
  printf -- '- %s: %s\n' "$(basename "$(dirname "$f")")" "$(sed -n 's/^description:[[:space:]]*//p' "$f")"
done)

wrong=0
total=0
while IFS=$'\t' read -r skill kind prompt; do
  want=$skill
  [ "$kind" = should_not ] && want=none
  answer=$(claude -p "Skills available:
$catalog

User request: $prompt

Which single skill, if any, applies? Reply with only the skill name, or none." | tr -d '[:space:]`' | tail -n1)
  total=$((total + 1))
  if [ "$kind" = should ] && [ "$answer" != "$want" ]; then
    echo "FAIL: [$skill] should trigger on: $prompt (got $answer)" >&2; wrong=$((wrong + 1))
  elif [ "$kind" = should_not ] && [ "$answer" = "$skill" ]; then
    echo "FAIL: [$skill] should not trigger on: $prompt" >&2; wrong=$((wrong + 1))
  fi
done < <(jq -r 'to_entries[] | .key as $s | .value | to_entries[] | .key as $k | .value[] | [$s, $k, .] | @tsv' evals/triggers.json)

echo "$((total - wrong))/$total trigger cases correct"
[ "$wrong" -eq 0 ]
