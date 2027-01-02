---
name: finish-task
description: Finish a board task — run the configured gates for the changed areas, ship the PR, wait for CI, run the retro, and move the task once merged. Use when a task's code is complete. Reads .agents/repo.json; under FACTORY_JOB runs offline and writes the Checks line.
---

# Finish Task

Generic closing move; wraps `ship-pr` and `session-retro`.

## Config

Load config with `config:repo-config`, required keys: `board.moveTask` and `board.commentTask`. Call the board tools by the names under `board.*`; tasks live on the factory board, there is no GitHub-issue mode. The invoking prompt or task context must supply the board task's title and id, using whatever id format the card has (a number, `T-123`, a UUID or a slug; never assume a prefix).

## 1. Gates

Invoke `dod`: its `dod-plan.sh` evaluates `.agents/repo.json` for the changed files and returns the exact `localCommands`. With `dod.pushGate: local` that is every matching area's gates (`lint`, `test`, `coverage`, `build`, `docs`) plus `dod.commands`; with `dod.pushGate: ci` it is the local area gates, plus `dod.commands` when a changed file matches `dod.fullLocalPaths` and not `dod.fullLocalSkipPaths` (CI/workflow/build/tooling/infra config, excluding hosted-runtime-only workflow/CD orchestration); otherwise `dod.commands` and `dod.ciOnly` stay delegated to hosted CI. Report gates that cannot run as `not run`, with the reason. Under `FACTORY_JOB` run `factory.finishCommand` instead when set. Never skip a local gate or call it not-needed.

## 2. Factory job (`FACTORY_JOB` set)

Offline: no `gh`, no push, no PR wait. Commit locally with a Conventional Commit message (`<type>[(<scope>)]: <summary>`; rules in `ship-pr`). Write `$FACTORY_OUTCOME_PATH`: first line the PR title (same Conventional Commit form), then what was done and what is left. The final line is exactly one `Checks: <gate>=<pass|fail|not run>, ...` line (one entry per gate run, no text after it); keep exactly one when rewriting. Stop here.

## 3. Interactive

1. Invoke `ship-pr` (rebase, push, open PR, auto-merge policy). Ensure the PR
   body links the board task on its own line, `Task: <task title> (<task id>)`
   (for example `Task: Fix login (142)`), using the card's id format, not only
   in prose or a commit message; if `ship-pr` opened it with `--fill`, edit the
   body before waiting on CI. Add any repo-specific body lines the calling
   convention requires.
2. Wait for CI with `ship-pr`'s `pr_wait.sh` (the `scripts/pr_wait.sh` in the `ship-pr` skill, or the repo's `prWaitCommand` if set; exit 0 green, 1 a check failed, 2 closed or conflicting). Run it in the foreground and don't report done before it exits. The default `mergeable` mode waits for green and conflict-free, matching the default no-auto-merge policy; pass `merged` only when the repo explicitly permits auto-merge and `ship-pr` armed it. Fix and repush on failure. On `merged`/merged exit 0, remove this task's worktree and branch right away: from the repo's main checkout invoke `git-cleanup` (the script skips the branch checked out where it runs, so don't run it from inside the task worktree).
3. Invoke `session-retro`, unless `dod` already started it for this work.
4. Follow the repository's closing convention. Unless the repo says otherwise,
   after merge `board.moveTask` the task to `done` and `board.commentTask` the PR
   link. A PR handed off for review (green and mergeable, not merged) is not
   done: leave the task and worktree in place and report the PR URL for the
   owner's review. A repo whose factory follows merges itself may move the task
   for you.
