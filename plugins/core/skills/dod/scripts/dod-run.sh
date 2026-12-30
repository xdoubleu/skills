#!/bin/sh
# Run (or verify a recorded pass for) the repo's configured definition of done.
# Reads .agents/repo.json via dod-plan.sh, runs every localCommands entry for the
# current worktree when no matching pass is recorded, and records the result in
# .git/dod-proof. Refuses to record when any command fails.
set -eu

dir=$(cd "$(dirname "$0")" && pwd)
root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "dod-run: not a git repo" >&2
  exit 1
}
cd "$root"
head=$(git rev-parse HEAD 2>/dev/null) || {
  echo "dod-run: no HEAD commit" >&2
  exit 1
}
proof=$(git rev-parse --git-path dod-proof)
stamp=$(git rev-parse --git-path dod-pass)
conf="$root/.agents/repo.json"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The tree hash covers uncommitted tracked and untracked changes, so a pass
# recorded before committing still matches the same content after the commit.
idx="$tmp/index"
if GIT_INDEX_FILE="$idx" git read-tree HEAD 2>/dev/null &&
  GIT_INDEX_FILE="$idx" git add -A >/dev/null 2>&1 &&
  tree=$(GIT_INDEX_FILE="$idx" git write-tree 2>/dev/null); then
  :
else
  tree=$(git rev-parse "HEAD^{tree}" 2>/dev/null || echo none)
fi

write_simple_proof() { # write_simple_proof <reason>
  jq -n --arg head "$head" --arg tree "$tree" \
    --arg checkedAt "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg reason "$1" \
    '{ok: true, head: $head, tree: $tree, planHash: "", checkedAt: $checkedAt,
      noDod: true, reason: $reason, commands: []}' >"$proof.tmp"
  mv "$proof.tmp" "$proof"
}

if [ ! -f "$conf" ]; then
  write_simple_proof "no .agents/repo.json"
  echo "dod: no .agents/repo.json; nothing to verify" >&2
  exit 0
fi
if ! jq empty "$conf" 2>/dev/null; then
  echo "dod-run: .agents/repo.json is invalid JSON" >&2
  rm -f "$proof" "$stamp"
  exit 1
fi
has_cmd=$(jq -r '(.dod.commands // []) | length' "$conf")
has_gates=$(jq -r '[(.areas // [])[] | (.gates // {}) | length] | add // 0' "$conf")
if [ "$has_cmd" = 0 ] && [ "$has_gates" = 0 ]; then
  write_simple_proof "no dod.commands or area gates"
  echo "dod: no definition of done configured" >&2
  exit 0
fi

plan=$(sh "$dir/dod-plan.sh") || {
  echo "dod-run: could not build the definition-of-done plan" >&2
  rm -f "$proof" "$stamp"
  exit 1
}
planHash=$(printf '%s' "$plan" | jq -cS . | git hash-object --stdin)

if [ -f "$proof" ] &&
  jq -e --arg tree "$tree" --arg planHash "$planHash" \
    '.ok == true and .tree == $tree and .planHash == $planHash' "$proof" >/dev/null 2>&1; then
  echo "dod: verified the recorded checks for this worktree" >&2
  exit 0
fi

results='[]'
failed=0
n=$(printf '%s' "$plan" | jq '.localCommands | length')
i=0
while [ "$i" -lt "$n" ]; do
  label=$(printf '%s' "$plan" | jq -r --argjson i "$i" '.localCommands[$i].label')
  kind=$(printf '%s' "$plan" | jq -r --argjson i "$i" '.localCommands[$i].kind')
  command=$(printf '%s' "$plan" | jq -r --argjson i "$i" '.localCommands[$i].command')
  echo "==> $label: $command" >&2
  status=pass
  if sh -c "$command"; then
    status=pass
  else
    status=fail
    failed=1
  fi
  results=$(printf '%s' "$results" |
    jq -c --arg label "$label" --arg kind "$kind" --arg command "$command" --arg status "$status" \
      '. + [{label: $label, kind: $kind, command: $command, status: $status}]')
  i=$((i + 1))
done

if [ "$failed" != 0 ]; then
  rm -f "$proof" "$stamp"
  echo "dod: configured checks failed; refusing to stamp" >&2
  exit 1
fi

printf '%s' "$plan" |
  jq -c --arg head "$head" --arg tree "$tree" --arg planHash "$planHash" \
    --argjson results "$results" --arg checkedAt "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    '{ok: true, head: $head, tree: $tree, planHash: $planHash, checkedAt: $checkedAt,
      pushGate: .pushGate, fullLocal: .fullLocal, fullLocalReason: .fullLocalReason,
      fullLocalMatches: .fullLocalMatches, fullLocalSkipMatches: .fullLocalSkipMatches,
      areas: .areas, commands: $results,
      delegatedCommands: .delegatedCommands, ciOnly: .ciOnly, ciCheck: .ciCheck}' >"$proof.tmp"
mv "$proof.tmp" "$proof"
echo "dod: all configured checks passed" >&2
