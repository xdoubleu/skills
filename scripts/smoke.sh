#!/usr/bin/env bash
# Per-harness smoke run: `smoke.sh claude|opencode`. Installs this marketplace into a
# throwaway home and checks every skill is listed. Needs the harness CLI; not part of
# `make check`.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
harness=${1:-}
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
expected=$(cd "$root" && git ls-files 'plugins/*/skills/*/SKILL.md' | xargs -n1 dirname | xargs -n1 basename | sort)

case "$harness" in
  claude)
    export HOME=$home
    claude plugin marketplace add "$root"
    name=$(jq -r .name "$root/.claude-plugin/marketplace.json")
    for p in $(jq -r '.plugins[].name' "$root/.claude-plugin/marketplace.json"); do
      claude plugin install "$p@$name"
    done
    listing=$(find "$home/.claude/plugins" -name SKILL.md | sed 's|/SKILL.md$||; s|.*/||' | sort -u)
    ;;
  opencode)
    export HOME=$home
    (cd "$home" && npx --yes skills add "$root" --all -y -a opencode)
    listing=$(find "$home" -name SKILL.md | sed 's|/SKILL.md$||; s|.*/||' | sort -u)
    ;;
  *) echo "usage: $0 claude|opencode" >&2; exit 2 ;;
esac

missing=$(comm -23 <(echo "$expected") <(echo "$listing"))
[ -z "$missing" ] || { echo "FAIL: $harness did not list: $missing" >&2; exit 1; }
echo "$harness: all $(echo "$expected" | wc -l) skills listed"
