---
name: repo-config
description: Load and check the repo's `.agents/repo.json` (board tool names, labels, gates, ops settings) for another skill. Use when a skill says "Load config with `repo-config`", or when asked what the repo's agent config holds.
---

# Repo Config

Run `scripts/repo-config.sh <key> ...` from the repo, one argument per required key as a dotted path (`board.getTask`). It prints the config as JSON, or exits 1 with one line: `repo.json: not found`, `repo.json: invalid JSON`, `repo.json: missing key "<path>"` or `repo.json: ambiguous (<repos>); cd into one`.

Run from a multi-repo workspace folder (not itself a git repo), it picks the one child repo whose config has every requested key and adds `_root`, that repo's path: `cd` there before any git, gate or worktree step.

On failure, the calling skill stops and says that line exactly. Never guess a default for a missing key. The schema is in this plugin's README (including `dod.pushGate` and `dod.fullLocalPaths`, which `development:dod` evaluates with its `scripts/dod-plan.sh`).

## Tool keys

A configured tool key (`board.*`, `ops.tools.*`, …) is a full MCP tool name or
its tail (`get_alerts`, `sentry__search_issues`), matched case-insensitively
against the end of a session tool's name. A configured tool missing from the
session counts as not configured: say so and stop.

## Repo facts

Read the repo's `AGENTS.md`, the `AGENTS.md` of each module in scope, and what
they link before working: the repo's docs hold its own tools, paths, thresholds
and exceptions. They win on repo facts; the skill wins on procedure.

## Board tools

Call the board tools by the names under `board.*`; tasks live on the factory
board, there is no GitHub-issue mode.
