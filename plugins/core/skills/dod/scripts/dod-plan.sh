#!/bin/sh
# Print the repo's definition-of-done plan as JSON for the current changes.
# Reads .agents/repo.json, matches areas[].paths and dod.fullLocalPaths against
# the changed files (vs origin/<default> or <default>, plus uncommitted), and
# lists the exact localCommands to run and the commands delegated to CI.
# Usage: sh dod-plan.sh [base-ref]
set -eu

root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "dod-plan: not a git repo" >&2
  exit 1
}
cd "$root"
f="$root/.agents/repo.json"
[ -f "$f" ] || { echo "repo.json: not found" >&2; exit 1; }
jq empty "$f" 2>/dev/null || { echo "repo.json: invalid JSON" >&2; exit 1; }

has_cmd=$(jq -r '(.dod.commands // []) | length' "$f")
has_gates=$(jq -r '[(.areas // [])[] | (.gates // {}) | length] | add // 0' "$f")
if [ "$has_cmd" = 0 ] && [ "$has_gates" = 0 ]; then
  echo "dod-plan: repo.json has no dod.commands or area gates (no definition of done)" >&2
  exit 1
fi

default=$(jq -r '.defaultBranch // "main"' "$f")
base=${1:-origin/$default}
git rev-parse --verify -q "$base" >/dev/null || base=$default
changed=$(
  {
    if mb=$(git merge-base "$base" HEAD 2>/dev/null) && [ -n "$mb" ]; then
      git diff --name-only "$mb" 2>/dev/null
    else
      git diff --name-only HEAD 2>/dev/null
    fi
    git ls-files --others --exclude-standard
  } | sed '/^$/d' | sort -u
)

matches_any() { # matches_any <file> <newline-separated shell-case globs>
  file=$1
  patterns=$2
  [ -n "$patterns" ] || return 1
  while IFS= read -r pat; do
    [ -n "$pat" ] || continue
    # shellcheck disable=SC2254 # the pattern is a glob on purpose
    case "$file" in $pat) return 0 ;; esac
  done <<EOF
$patterns
EOF
  return 1
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' "$changed" >"$tmp/changed"
: >"$tmp/areas"
: >"$tmp/full_matches"
: >"$tmp/skip_matches"

n=$(jq '.areas // [] | length' "$f")
i=0
while [ "$i" -lt "$n" ]; do
  name=$(jq -r --argjson i "$i" '.areas[$i].name // ("area" + ($i | tostring))' "$f")
  paths=$(jq -r --argjson i "$i" '.areas[$i].paths[]?' "$f")
  matched=0
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    if matches_any "$file" "$paths"; then
      matched=1
      break
    fi
  done <<EOF
$changed
EOF
  [ "$matched" = 1 ] && printf '%s\n' "$name" >>"$tmp/areas"
  i=$((i + 1))
done

pushGate=$(jq -r '.dod.pushGate // "local"' "$f")
fullLocal=false
cause=""
if [ "$pushGate" = "ci" ]; then
  fullPaths=$(jq -r '.dod.fullLocalPaths[]?' "$f")
  skipPaths=$(jq -r '.dod.fullLocalSkipPaths[]?' "$f")
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    if matches_any "$file" "$fullPaths"; then
      if matches_any "$file" "$skipPaths"; then
        printf '%s\n' "$file" >>"$tmp/skip_matches"
      else
        printf '%s\n' "$file" >>"$tmp/full_matches"
        fullLocal=true
      fi
    fi
  done <<EOF
$changed
EOF
  if [ "$fullLocal" = true ]; then
    cause="changed file matches dod.fullLocalPaths"
  elif [ -s "$tmp/skip_matches" ]; then
    cause="changed files match dod.fullLocalSkipPaths: hosted runtime only, dod.commands delegated to CI"
  else
    cause="pushGate ci: dod.commands delegated to CI"
  fi
else
  fullLocal=true
  cause="pushGate local"
fi

jq -n \
  --slurpfile cfg "$f" \
  --arg pushGate "$pushGate" \
  --arg cause "$cause" \
  --argjson fullLocal "$fullLocal" \
  --rawfile changed "$tmp/changed" \
  --rawfile areas "$tmp/areas" \
  --rawfile matched "$tmp/full_matches" \
  --rawfile skipped "$tmp/skip_matches" '
  def lines: split("\n") | map(select(length > 0));
  ($cfg[0]) as $c |
  ($areas | lines) as $an |
  ($c.areas // []) | to_entries |
  map(.value + {name: (.value.name // ("area" + (.key | tostring)))}) as $allAreas |
  [ $allAreas[] | select(.name as $n | $an | index($n)) | . as $a |
    ((.gates // {}) | to_entries[]) |
    {kind: "gate", area: $a.name, gate: .key, command: .value} ] as $gates |
  (if $pushGate == "ci" then ($c.dod.preflight // []) else [] end) as $pre |
  (if ($pushGate == "local" or $fullLocal) then ($c.dod.commands // []) else [] end) as $cmds |
  (if ($pushGate == "ci" and ($fullLocal | not)) then ($c.dod.commands // []) else [] end) as $delegated |
  {
    pushGate: $pushGate,
    fullLocal: $fullLocal,
    fullLocalReason: $cause,
    fullLocalMatches: ($matched | lines),
    fullLocalSkipMatches: ($skipped | lines),
    changedFiles: ($changed | lines),
    areas: $an,
    localCommands: (
      ($gates | map(. + {label: (.area + "/" + .gate)})) +
      ($pre | map({kind: "preflight", label: "preflight", command: .})) +
      ($cmds | map({kind: "command", label: "dod.commands", command: .}))
    ),
    delegatedCommands: ($delegated | map({kind: "command", label: "dod.commands", command: .})),
    ciOnly: ($c.dod.ciOnly // []),
    ciCheck: ($c.dod.ciCheck // null)
  }'
