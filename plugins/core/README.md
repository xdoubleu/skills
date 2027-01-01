# core

Every portable skill and hook of this marketplace, in one plugin (skills are
`core:<skill>`). Install with `/plugin install core@xdoubleu-skills`.

| Area | Skills / hooks | Docs |
|---|---|---|
| Task lifecycle | `plan`, `implement-work`, `code-design`, `capture-context`, `dod`, `start-task`, `finish-task`, `refine-task`, `refine-feature`, `task-worktree`, `ship-pr`, `git-cleanup`, `repo-config`; SessionStart, PreToolUse and Stop hooks | below |
| Ops routines | `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`, `factory-retro`, `board-hygiene`, `prod-pentest` (manual; scheduled routines paused) | `ops-routines.md` |
| Agent hygiene | `session-retro`, `skill-placement-review`, `skill-evals` | their `SKILL.md` |
| Grilling | `grilling` (vendored, MIT) | `skills/grilling/VENDORED.md` |
| Doc budgets | PostToolUse edit hook, OpenCode port, CI scripts in `scripts/` | `doc-budgets.md` |

Tests: `bash plugins/core/tests/run.sh` (run by `make check`).

## Task lifecycle

Generic start / finish / refine skills for repos whose tasks live on the
factory board (the `factory_*` MCP tools). No skill hard-codes a repo: a repo
with only `.agents/repo.json` can run `start-task` and `finish-task`.
There is no GitHub-issue mode.

| Skill | Wraps | Does |
|---|---|---|
| `start-task` | `task-worktree` | Read the task, move it to In progress, fresh worktree, plan. |
| `dod` | none | Run every gate for the changed areas plus the repo's extra checks, then stamp `HEAD`; a `PreToolUse` hook blocks `git push` / `gh pr create` without the stamp. |
| `finish-task` | `dod`, `ship-pr`, `session-retro` | Run the gates for the changed areas, ship, wait for CI, retro, move the task. |
| `refine-task` | `grilling` | Grill one task's scope, then write its spec/labels/priority; leaves the card in Backlog (only the owner moves to Ready). |
| `refine-feature` | `grilling` | Same for a feature: slice it into tasks that each fit one job. |

It also ships the git steps the skills wrap (`task-worktree`, `ship-pr`) and
`git-cleanup`. `session-retro` and the vendored `grilling` (not the third-party
`mattpocock-skills` one) ship in this plugin too. OpenCode: install the skills with `npx skills add xdoubleu/skills -g -a opencode --skill '*'` and the hooks with `opencode plugin add 'github:xdoubleu/skills#main::path:plugins/core'` (the package's `opencode/server.js` runs the same hook scripts as `hooks/hooks.json`).

## Config: `.agents/repo.json`

```json
{
  "repoId": "tools",
  "defaultBranch": "main",
  "board": {
    "getTask": "mcp__board__factory_get_task",
    "listTasks": "mcp__board__factory_list_tasks",
    "createTask": "mcp__board__factory_create_task",
    "updateTask": "mcp__board__factory_update_task",
    "moveTask": "mcp__board__factory_move_task",
    "commentTask": "mcp__board__factory_comment_task"
  },
  "labels": {
    "types": ["bug", "feature", "chore", "spike"],
    "scopes": ["api", "web"],
    "fallbackScope": "platform"
  },
  "priorityRule": "p0 = outage or data loss; p1 = blocks users or other tasks; p2 = everything else",
  "areas": [
    {
      "name": "api",
      "paths": ["api/**"],
      "gates": {
        "lint": "make -C api lint",
        "test": "make -C api test",
        "coverage": "make -C api test/cov/diff",
        "build": "make -C api build",
        "docs": "make docs/budget"
      }
    }
  ],
  "dod": {
    "pushGate": "ci",
    "preflight": ["make lint/docs", "git diff --check"],
    "fullLocalPaths": [".github/**", "Makefile", "scripts/**"],
    "fullLocalSkipPaths": [".github/workflows/**"],
    "commands": ["make ci"],
    "ciOnly": ["Kobo Gateway (macOS)", "Nix Flake"],
    "ciCheck": "ci-pass"
  },
  "factory": { "finishCommand": "make factory/finish" }
}
```

| Key | Required | Meaning |
|---|---|---|
| `repoId` | yes | Repo id passed to the board's `createTask`/`listTasks`. |
| `defaultBranch` | no | Default `main`. |
| `board.getTask`, `board.moveTask`, `board.commentTask` | yes | Board tool names the skills call (`refine-task`/`refine-feature` do not need `moveTask`: they leave cards in Backlog). |
| `board.listTasks`, `board.createTask`, `board.updateTask` | for `refine-*` | Needed to search, slice and rewrite tasks. |
| `labels.types`, `labels.scopes` | yes | Allowed labels. `fallbackScope` is used when no scope fits. |
| `priorityRule` | yes | One line telling `refine-*` how to choose p0/p1/p2. |
| `areas[]` | no | Gates split by path: `name`, `paths` (globs), `gates`. A repo whose one command picks its own checks lists only `dod.commands`. |
| `areas[].gates` | in an area | Command per gate: `lint`, `test`, `coverage`, `build`, `docs`. Omit a gate the area lacks; a listed gate always runs. |
| `dod.pushGate` | no | `local` (default): before pushing, `dod` runs matching area gates and `dod.commands`. `ci`: before pushing, `dod` runs matching area gates and `dod.preflight` only; hosted CI runs the full gate, unless a changed file matches `dod.fullLocalPaths`. |
| `dod.fullLocalPaths` | no | Shell-case globs (same as `areas[].paths`) for CI, workflow, build, tooling or infra config. Under `pushGate: ci`, any changed file matching promotes `dod.commands` to required local commands (`dod-plan.sh` sets `fullLocal: true`), unless it also matches `dod.fullLocalSkipPaths`. |
| `dod.fullLocalSkipPaths` | no | Shell-case globs for hosted-runtime-only changes (e.g. GitHub Actions workflow/CD orchestration) that must stay delegated to hosted CI even under `fullLocalPaths`; `dod-plan.sh` reports them in `fullLocalSkipMatches` and still runs area gates plus `preflight`. Do not use for code, build, tooling or infra changes a local gate covers. |
| `dod.preflight` | no | Extra local commands run before pushing when `dod.pushGate` is `ci` (e.g. fast lint/script checks); may be empty. |
| `dod.commands` | without `areas`, or as full gate | Repo-wide commands `dod` runs after any area gates in `local` mode, or when `fullLocalPaths` matches under `ci`; otherwise the full hosted gate in `ci` mode (e.g. `make ci`). |
| `dod.ciOnly` | no | CI checks no local command covers; `dod` lists them as `not run` (or `delegated to CI`) so a local pass is not mistaken for full coverage. |
| `dod.ciCheck` | no | Name of the required hosted aggregate check (e.g. `ci-pass`) named in `dod`'s CI-first report. |
| `autoMerge` | no | Absent or `never`: agents never arm auto-merge or merge; every PR waits for the owner's review (the default). `allow`: the repo explicitly allows auto-merge, and `ship-pr`'s size rule (or the repo's own criteria) decides. Never override Renovate's own auto-merge setting. |
| `prWaitCommand` | no | Overrides the bundled `skills/ship-pr/scripts/pr_wait.sh <pr> [merged\|mergeable]`, which waits for the PR's checks, then its merge (default `mergeable`: green and conflict-free, for review without auto-merge). |
| `worktreeRoot` | no | Where `task-worktree` puts this repo's worktrees; `~` and `{repo}` expand, relative paths are from the repo root. Default `<parent of the main checkout>/_worktrees/<repo>` (e.g. `~/github/_worktrees/tools`). |
| `decisionLog` | no | Optional path of the decision log `capture-context` appends to (`~` expands). Absent: `capture-context` writes to the plan or doc the session is already working from and says so; it never invents a path. |
| `factory.finishCommand` | no | Single command that runs every gate offline and prints the `Checks:` line. If absent, the skill runs each area's gates itself. |

Every skill loads it through `repo-config` (`skills/repo-config/scripts/repo-config.sh <key> ...`): a
missing file, invalid JSON or a missing required key stops the skill with
`repo.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found` / `ambiguous`). From a multi-repo workspace folder it uses the single child repo whose config has every requested key and adds `_root` (its path).

## Enforcement

`hooks/hooks.json` adds a `PreToolUse` hook on Bash. In a repo with `.agents/repo.json` it blocks `git push` and `gh pr create` unless `HEAD` carries a valid stamp `dod-mark.sh` writes to `.git/dod-pass`; any new commit invalidates it. It is off under `FACTORY_JOB`. `dod-mark.sh` calls `dod-run.sh`, which evaluates config and changed files with `dod-plan.sh` into the exact `localCommands` (including promoting `dod.commands` when `dod.fullLocalPaths` matches), runs every missing/stale command, records the passing per-command results in `.git/dod-proof`, and refuses to stamp on failure. The stamp JSON records `HEAD`, the worktree tree hash, `fullLocal` and every command's status, so the hook verifies that the configured preflight/full-local checks passed rather than that a stamp file merely exists. The stamp proves whatever `dod.pushGate` defines: the full local gate in `local` repos, or the configured local pre-flight (plus any promoted full gate) in `ci` repos, where hosted required checks still gate merge.

A `Stop` hook (`skills/ship-pr/scripts/pr-stop-guard.sh`) blocks ending a turn while the current branch's open PR has pending or failing checks or merge conflicts, pointing the agent back to `ship-pr`'s `pr_wait.sh`. It is off under `FACTORY_JOB` and allows one stop-hook continuation (`stop_hook_active`) so a session cannot loop. The OpenCode port runs the same guard after `git push` and `gh pr create` because OpenCode has no Stop hook.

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
to Ready. `refine-task` and `refine-feature` keep spikes in Backlog / Needs you.
