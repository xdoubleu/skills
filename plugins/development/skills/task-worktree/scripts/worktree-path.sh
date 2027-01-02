#!/usr/bin/env bash
# worktree-path.sh <branch>: print the absolute path a new worktree for <branch> goes to.
# Root: `worktreeRoot` in the repo's .agents/repo.json ("~" and "{repo}" expand),
# else <parent of the main checkout>/_worktrees/<repo>. One folder per repo keeps
# worktrees out of the repo list and easy to hide in an editor.
set -euo pipefail
branch=${1:?usage: worktree-path.sh <branch>}
common=$(git rev-parse --path-format=absolute --git-common-dir)
main=$(dirname "$common")
repo=$(basename "$main")
root=""
cfg="$main/.agents/repo.json"
if [ -f "$cfg" ] && command -v jq >/dev/null; then
  root=$(jq -r '.worktreeRoot // empty' "$cfg" 2>/dev/null || true)
fi
if [ -z "$root" ]; then
  root="$(dirname "$main")/_worktrees/{repo}"
fi
root=${root//\{repo\}/$repo}
case $root in "~"*) root="$HOME${root#"~"}" ;; esac
case $root in /*) ;; *) root="$main/$root" ;; esac
echo "$root/${branch//\//-}"
