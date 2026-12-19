---
name: dod
description: Run the repo's definition of done before any push or PR — every configured gate for the changed areas plus the repo's extra checks, then record the pass for this commit. Use before pushing, opening or updating a PR, fixing a red PR, or when asked "is this done", "run the gates", "run CI locally".
---

# Definition of done

The one definition of "ready to push". `ship-pr`, `finish-task` and `red-pr-repair` call it; call it yourself before any `git push` or `gh pr create`, including a one-line fix to a red PR.

## Config

Read `.agents/repo.json`, or the legacy `.claude/repo.config.json` when that is absent (same file; schema: this plugin's README). Missing file, invalid JSON or no `areas`: stop and say exactly `repo.config.json: missing key "areas"` (or `invalid JSON` / `not found`). Never guess a gate.

## 1. Run

1. List changed files: `git diff --name-only origin/<default>...HEAD` plus uncommitted.
2. Run every gate of every `areas[]` whose `paths` match, then every command in `dod.commands` (repo-wide checks, e.g. the repo's full local CI). A gate listed in config always runs, even for a docs-only diff.
3. Run to the end; collect every failure before fixing, so one pass finds them all.
4. Fix failures and rerun the failed gates. Never skip, weaken or quarantine a gate, and never bypass hooks.

A gate that cannot run here (needs docker, nix, macOS, secrets) is `not run: <reason>`. List each `dod.ciOnly` entry the same way: those are checks CI runs that no local command covers. Say it plainly in the report; a local pass does not stand in for them.

## 2. Record

Only when every runnable gate passed and the worktree has no uncommitted tracked changes:

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/dod-mark.sh"
```

It stamps the current `HEAD`. The task-lifecycle `PreToolUse` hook blocks `git push` and `gh pr create` unless the stamp matches `HEAD`, so any new commit, including a rebase, needs a fresh run.

## 3. Report

One line per gate: `<area>/<gate>=pass|fail|not run (<reason>)`, then the `ciOnly` list. Under `FACTORY_JOB` this feeds the `Checks:` line `finish-task` writes.
