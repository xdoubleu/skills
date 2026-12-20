#!/usr/bin/env bash
# The repo's gates: `check.sh lint|test|docs`. Each prints what failed and exits 1.
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0
bad() { echo "FAIL: $*" >&2; fail=1; }

lint() {
  # Every JSON file parses; every shell script is executable and shellcheck-clean.
  while IFS= read -r f; do
    jq empty "$f" 2>/dev/null || bad "$f is not valid JSON"
  done < <(git ls-files '*.json')
  # Skill code lives in skills/<skill>/scripts/, never loose beside SKILL.md.
  while IFS= read -r f; do
    bad "$f: move into its skill's scripts/ folder"
  done < <(git ls-files 'plugins/*/skills/*/*.sh' 'plugins/*/skills/*/*.mjs' 'plugins/*/skills/*/*.js' \
    | grep -vE '^plugins/[^/]+/skills/[^/]+/scripts/' || true)
  scripts=$(git ls-files '*.sh')
  for f in $scripts; do
    [ -x "$f" ] || bad "$f is not executable"
  done
  if [ -n "$scripts" ]; then
    # shellcheck disable=SC2086 # one path per word; repo paths have no spaces
    shellcheck -S warning $scripts || bad "shellcheck"
  fi
}

test_() {
  # Every shell script parses, and the marketplace lists exactly the plugins on disk,
  # each with a plugin.json whose name is its directory.
  while IFS= read -r f; do
    bash -n "$f" || bad "$f does not parse"
  done < <(git ls-files '*.sh')
  listed=$(jq -r '.plugins[] | .name + " " + .source' .claude-plugin/marketplace.json)
  while read -r name source; do
    [ "$source" = "./plugins/$name" ] || bad "marketplace: $name has source $source"
    manifest="plugins/$name/.claude-plugin/plugin.json"
    [ -f "$manifest" ] || { bad "marketplace: $name has no $manifest"; continue; }
    [ "$(jq -r .name "$manifest")" = "$name" ] || bad "$manifest: name is not $name"
  done <<< "$listed"
  for dir in plugins/*/; do
    name=$(basename "$dir")
    grep -qx "$name ./plugins/$name" <<< "$listed" || bad "$name is not in marketplace.json"
    # Plugins float with the commit, so no version field.
    [ "$(jq 'has("version")' "plugins/$name/.claude-plugin/plugin.json")" = false ] \
      || bad "plugins/$name: plugin.json must not set version (see docs/policy.md)"
    # Hook commands must point at scripts that exist.
    if [ -f "plugins/$name/hooks/hooks.json" ]; then
      while IFS= read -r script; do
        [ -f "plugins/$name/$script" ] || bad "plugins/$name: hook runs missing $script"
      done < <(grep -oE '(skills/[A-Za-z0-9_-]+/)?scripts/[A-Za-z0-9_.-]+\.(sh|mjs|js)' "plugins/$name/hooks/hooks.json" | sort -u)
    fi
    # A plugin's own tests run as part of the gate.
    if [ -f "plugins/$name/tests/run.sh" ]; then
      bash "plugins/$name/tests/run.sh" >/dev/null || bad "plugins/$name tests failed"
    fi
  done
}

docs() {
  # Every SKILL.md opens with frontmatter naming its directory and describing it
  # with a trigger ("Use ..."), within the 1024-char limit; skill names are unique
  # because the skills CLI flattens plugins; every plugin is listed in the README.
  dups=$(git ls-files '*SKILL.md' | xargs -n1 dirname | xargs -n1 basename | sort | uniq -d)
  [ -z "$dups" ] || bad "duplicate skill names: $dups"
  while IFS= read -r f; do
    [ "$(wc -l < "$f")" -le 500 ] || bad "$f is over 500 lines"
  done < <(git ls-files '*SKILL.md')
  for dir in plugins/*/; do
    name=$(basename "$dir")
    grep -q "\*\*$name\*\*" README.md || bad "README.md does not list plugin $name"
  done
  while IFS= read -r f; do
    dir=$(basename "$(dirname "$f")")
    front=$(awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} NR>1{print}' "$f")
    [ -n "$front" ] || { bad "$f has no frontmatter"; continue; }
    name=$(sed -n 's/^name:[[:space:]]*//p' <<< "$front")
    [ "$name" = "$dir" ] || bad "$f: name is '$name', not '$dir'"
    desc=$(sed -n 's/^description:[[:space:]]*//p' <<< "$front")
    [ -n "$desc" ] || bad "$f has no description"
    [ "${#desc}" -le 1024 ] || bad "$f: description is over 1024 chars"
    grep -q '[Uu]se ' <<< "$desc" || bad "$f: description says no when to use it"
  done < <(git ls-files '*SKILL.md')
  # Every skill has two or more should and should_not trigger prompts, and no case
  # names a missing skill (scripts/eval-triggers.sh runs them).
  skills=$(git ls-files '*SKILL.md' | xargs -n1 dirname | xargs -n1 basename | sort)
  for s in $skills; do
    [ "$(jq --arg s "$s" '[(.[$s].should // [] | length), (.[$s].should_not // [] | length)] | min' evals/triggers.json)" -ge 2 ] \
      || bad "evals/triggers.json: $s needs 2+ should and 2+ should_not prompts"
  done
  extra=$(comm -13 <(echo "$skills") <(jq -r 'keys[]' evals/triggers.json | sort))
  [ -z "$extra" ] || bad "evals/triggers.json names unknown skills: $extra"
}

case "${1:-}" in
  lint) lint ;;
  test) test_ ;;
  docs) docs ;;
  *) echo "usage: $0 lint|test|docs" >&2; exit 2 ;;
esac
exit "$fail"
