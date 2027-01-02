# shellcheck shell=bash disable=SC2154
# Sourced by the lint scripts: resolve the config into $config, a file holding
# the built-in defaults with the repo's config (if any) laid over them; a key
# the repo sets replaces the default. Looks in .agents/ then .claude/ unless
# --config named a file. Needs $config_arg (may be empty) and CWD at the root.
defaults='{
  "budgets": [
    {"glob": "AGENTS.md", "maxLines": 150}, {"glob": "*/AGENTS.md", "maxLines": 150},
    {"glob": "CLAUDE.md", "maxLines": 150}, {"glob": "*/CLAUDE.md", "maxLines": 150},
    {"glob": "docs/*.md", "maxLines": 450}
  ],
  "pathCheck": ["AGENTS.md", "*/AGENTS.md", "CLAUDE.md", "*/CLAUDE.md"],
  "commentDocRefs": {"exclude": ["*.md", "docs/*"]}
}'
repo_config=""
for c in ${config_arg:-.agents/doc-budgets.json .claude/doc-budgets.json}; do
  [ -f "$c" ] && { repo_config=$c; break; }
done
config=$(mktemp)
trap 'rm -f "$config"' EXIT
if [ -n "$repo_config" ]; then
  jq -s '.[0] * .[1]' <(printf '%s' "$defaults") "$repo_config" > "$config"
else
  printf '%s' "$defaults" > "$config"
fi
