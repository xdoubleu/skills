# development

The coding and shipping loop for repos whose tasks live on the factory board.
Skills are `development:<skill>`. Install with
`/plugin install development@xdoubleu-skills`; it also needs the `config`
plugin for `config:repo-config`.

| Skill | Wraps | Does |
|---|---|---|
| `plan` | none | On request: a ~25-line plan in `plan-for-review.md`, then wait. |
| `implement-work` | `task-worktree`, `code-design`, `dod` | Orchestrates a plan slice by slice: Opus writes failing tests, Sonnet implements, gates, read-only reviewers, `FOLLOWUPS.md`. |
| `code-design` | none | Design rules for reviews and implementation. |
| `conventional-commits` | none | Commit message and PR title format (Conventional Commits). |
| `capture-context` | none | Writes the user's added context and decisions down in the same turn. |
| `dod` | none | Run every gate for the changed areas plus the repo's extra checks, then stamp `HEAD`; a `PreToolUse` hook blocks `git push` / `gh pr create` without the stamp. |
| `start-task` | `task-worktree` | Read the task, move it to In progress, fresh worktree, plan. |
| `finish-task` | `dod`, `ship-pr`, `session-retro` | Run the gates for the changed areas, ship, wait for CI, retro, move the task. |
| `task-worktree` | none | Fresh worktree off the default branch. |
| `ship-pr` | `dod` | Rebase, push, PR, auto-merge policy (never by default), wait for CI in the foreground. |
| `git-cleanup` | none | A `SessionStart` hook plus a skill that prunes merged worktrees and branches, squash merges included. |
| `session-retro` | none | Reflects on a session's own tool-call/CI history and ships the smallest fix as its own PR when something real turns up. |

Refinement and board analysis live in `product-analysis`; routine operations
live in `operations`. No skill hard-codes a repo: a repo with only
`.agents/repo.json` can run `start-task` and `finish-task`. There is no
GitHub-issue mode. The `.agents/repo.json` schema is in the `config` plugin README.

## Hooks

`hooks/hooks.json` adds:

- **SessionStart**: `git-cleanup.sh`, and the `capture-context` reminder.
- **PreToolUse on Bash**: in a repo with `.agents/repo.json`, blocks `git push`
  and `gh pr create` unless `HEAD` carries a valid stamp `dod-mark.sh` writes to
  `.git/dod-pass`; any new commit invalidates it. It is off under `FACTORY_JOB`.
  `dod-mark.sh` calls `dod-run.sh`, which evaluates config and changed files
  with `dod-plan.sh` into the exact `localCommands` (including promoting
  `dod.commands` when `dod.fullLocalPaths` matches), runs every missing/stale
  command, records the passing per-command results in `.git/dod-proof`, and
  refuses to stamp on failure. The stamp JSON records `HEAD`, the worktree tree
  hash, `fullLocal` and every command's status, so the hook verifies that the
  configured full-local checks passed rather than that a stamp file merely
  exists. The stamp proves whatever `dod.pushGate` defines: the full local
  gate in `local` repos, or the configured local area gates (plus any promoted
  full gate) in `ci` repos, where hosted required checks still gate merge. Fast
  commit-time checks belong in the repo's own git pre-commit hook.
- **Stop**: blocks ending a turn while the current branch's open PR has
  pending or failing checks or merge conflicts, pointing back to `ship-pr`.

OpenCode: install the skills with `npx skills add xdoubleu/skills -g -a opencode --skill '*'`
and the hooks with
`opencode plugin add 'github:xdoubleu/skills#main::path:plugins/development'`
(the package's `opencode/server.js` runs the same hook scripts as
`hooks/hooks.json`, including the PR guard after a push).

## Factory jobs (when the factory runs)

The legacy factory and runner are paused/removed; this mode is retained for
when the factory returns and is not active today. When `FACTORY_JOB` is set,
`finish-task` runs the gates offline, never calls `gh` or the PR wait, and does
not push: it commits, writes the outcome to `$FACTORY_OUTCOME_PATH` (first line
= PR title) and ends it with a single `Checks: lint=pass, test=pass, ...` line
the runner parses.

## Spikes

Only the owner moves cards to Ready; agents and routines leave or file cards
in Backlog. A spike is settled interactively during refinement and never moves
to Ready.

## Tests

`bash plugins/development/tests/run.sh` (run by `make check`).
