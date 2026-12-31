---
name: start-task
description: Begin a task from the factory board — read it, move it to In progress, create a fresh worktree, and plan. Use when asked to start a board task by id or title, or to pick up a board task. Reads .agents/repo.json.
---

# Start Task

Generic opening move for a board task; wraps `task-worktree`.

## Config

Load config with `core:repo-config`, required keys: `repoId`, `board.getTask`, `board.moveTask`, `board.commentTask`. Call the board tools by the names under `board.*`; tasks live on the factory board, there is no GitHub-issue mode.

1. Fetch the task with `board.getTask`. Read the body, comments and linked jobs.
2. Fit check: if it clearly cannot be done in one job (several areas, or a migration plus new API plus UI), do not start. Slice it with `board.createTask` (Backlog, `repoId`) and comment the ids on the task.
3. If the task is a spike, or labelled with no matching `labels.types`, say so; spikes are settled interactively, not by an unattended job.
4. Move it to `in_progress` with `board.moveTask` (skip under `FACTORY_JOB`; the runner owns status).
5. Invoke `task-worktree` and create the worktree with its `scripts/new-worktree.sh`, never a hand-run `git worktree add` (default branch from `defaultBranch`, else `main`). Name the branch `<task-id-lowercase>-<short-slug>` using the board's own id in whatever format the card has (a plain number, `T-1400`, a UUID or a slug; lowercase it and replace characters outside `a-z0-9` with `-`), not an ad-hoc prefix. Under `FACTORY_JOB` the runner already checked out the branch: do not create another.
6. Learn which gates will apply (`dod.commands`, `dod.preflight`, `dod.fullLocalPaths`, and `areas[].paths` if the repo lists areas), and note them in the plan.
7. Plan, then implement. Hand off to `finish-task` when done.
