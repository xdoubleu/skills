#!/bin/sh
# Stamp HEAD as having passed the definition of done. Refuses on a dirty tree.
set -eu
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "dod-mark: uncommitted tracked changes; commit them, then rerun the gates" >&2
  exit 1
fi
git rev-parse HEAD > "$(git rev-parse --git-path dod-pass)"
echo "dod: stamped $(git rev-parse --short HEAD)"
