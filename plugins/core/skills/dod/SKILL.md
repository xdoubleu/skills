---
name: dod
description: Run the repo's definition of done before any push or PR — every configured gate for the changed areas plus the repo's extra checks, then record the pass for this commit. Use before pushing, opening or updating a PR, fixing a red PR, or when asked "is this done", "run the gates", "run CI locally".
---

# Definition of done

The one definition of "ready to push". `ship-pr`, `finish-task` and `red-pr-repair` call it; call it yourself before any `git push` or `gh pr create`, including a one-line fix to a red PR.

## Config

Load config with `repo-config`. The gates are `dod.commands` (repo-wide, e.g. the repo's full local CI) and, when the repo splits them by path, `areas[]`. A repo with neither has no definition of done: say so and stop. Never guess a gate.

## 1. Run

1. List changed files: `git diff --name-only origin/<default>...HEAD` plus uncommitted.
2. Run every gate of every `areas[]` whose `paths` match, then every command in `dod.commands`. A gate listed in config always runs, even for a docs-only diff.
3. Run to the end; collect every failure before fixing, so one pass finds them all.
4. Fix failures and rerun the failed gates. Never skip, weaken or quarantine a gate, and never bypass hooks.
5. Before starting a long local gate, check whether another one is already running for the same repo (for example `pgrep -fl <gate-command>`). A wrapper's lock does not cover the bare gate: two full checks at once compete for build tools, ports and test databases, and can fail each other. Wait for or stop the other one first.
6. Run long gates in the background without a short command timeout. A timed-out gate is not a result; let it finish, or use a parallel full-check wrapper only when no other full check is running.

A gate that cannot run here (needs docker, nix, macOS, secrets) is `not run: <reason>`. List each `dod.ciOnly` entry the same way: those are checks CI runs that no local command covers. Say it plainly in the report; a local pass does not stand in for them. If a gate is skipped only because a tool is missing from PATH, try the project's dev shell or tool directory before reporting it as not run.

## 2. Design review

When the change touches code, a reviewer checks it as `code-design` describes under
Reviewing. One review covers the change: run it again only when later commits alter the
design (a new type, interface, dependency or decision), not for a small fix. Fix `REWORK`
findings and rerun the gates; name the debt you leave in the report. Under `FACTORY_JOB`
skip it and leave it out of the report.

## 3. Record

Only when every runnable gate passed, the design review is not `REWORK` and the worktree has no uncommitted tracked changes:

```bash
sh "scripts/dod-mark.sh"
```

It stamps the current `HEAD`. The core plugin's `PreToolUse` hook blocks `git push` and `gh pr create` unless the stamp matches `HEAD`, so any new commit, including a rebase, needs a fresh run. Run the stamp script in its own shell command and the push or PR creation in a later command: a combined `dod-mark && git push` is blocked before the stamp is written.

## 4. Report

One line per gate: `<area>/<gate>=pass|fail|not run (<reason>)`, then
`design=<verdict>|not run (<reason>)` and the `ciOnly` list. Add how long the slowest gate
took and which gates failed before they passed. Under `FACTORY_JOB` this feeds the `Checks:` line `finish-task` writes.

## 5. Retro

Once the push's PR checks have finished, invoke `session-retro` with those times and
failures, whether or not a task or `finish-task` is involved. Run it once per piece of work,
not per push; for a stack of PRs, once at the end. Skip it under `FACTORY_JOB`.
