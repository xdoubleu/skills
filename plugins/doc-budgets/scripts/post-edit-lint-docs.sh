#!/usr/bin/env bash
# Claude Code PostToolUse hook: run the doc checks on the edited file.
# The file's own git repo decides the config, not the session's directory: a session
# may start in a parent folder of many repos. Files outside a repo are skipped.
# Exit 2 feeds the violations back to the model; silent otherwise.
set -uo pipefail
dir=$(cd "$(dirname "$0")" && pwd)
file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null)
[ -n "$file" ] || exit 0
if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then cd "$CLAUDE_PROJECT_DIR" || exit 0; fi
cd "$(dirname "$file")" 2>/dev/null || exit 0
git rev-parse --show-toplevel >/dev/null 2>&1 || exit 0
# Physical path, as git reports the root, so the lints can make it repo-relative.
file="$(pwd -P)/$(basename "$file")"

out=$({ "$dir/lint_docs.sh" "$file"; "$dir/lint_doc_paths.sh" "$file"; } 2>&1 >/dev/null)
if [ -n "$out" ]; then
  echo "$out" >&2
  exit 2
fi
