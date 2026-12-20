---
name: repo-config
description: Load and check the repo's `.agents/repo.json` (board tool names, labels, gates, ops settings) for another skill. Use when a skill says "Load config with `repo-config`", or when asked what the repo's agent config holds.
---

# Repo Config

Run `${CLAUDE_PLUGIN_ROOT}/skills/repo-config/scripts/repo-config.sh <key> ...` from the repo, one argument per required key as a dotted path (`board.getTask`). It prints the config as JSON, or exits 1 with one line: `repo.json: not found`, `repo.json: invalid JSON` or `repo.json: missing key "<path>"`.

On failure, the calling skill stops and says that line exactly. Never guess a default for a missing key. The schema is in this plugin's README.
