# core

Every portable skill and hook of this marketplace, in one plugin (skills are
`core:<skill>`). Install with `/plugin install core@xdoubleu-skills`.

| Area | Skills / hooks | Docs |
|---|---|---|
| Task lifecycle | `plan`, `implement-work`, `code-design`, `design-review`, `capture-context`, `dod`, `start-task`, `finish-task`, `refine-task`, `refine-feature`, `task-worktree`, `ship-pr`, `git-cleanup`, `repo-config`; SessionStart and PreToolUse hooks | below |
| Ops routines | `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`, `factory-retro`, `board-hygiene`, `prod-pentest` | `ops-routines.md` |
| Agent hygiene | `session-retro`, `skill-placement-review` | their `SKILL.md` |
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
| `refine-task` | `grilling` | Grill one task's scope, then write its body/labels/priority. |
| `refine-feature` | `grilling` | Same for a feature: slice it into tasks that each fit one job. |

It also ships the git steps the skills wrap (`task-worktree`, `ship-pr`) and
`git-cleanup`. `session-retro` and the vendored `grilling` (not the third-party
`mattpocock-skills` one) ship in this plugin too. OpenCode: `npx skills add xdoubleu/skills -a opencode --skill start-task --skill finish-task --skill refine-task --skill refine-feature`.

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
    "commands": ["make ci"],
    "ciOnly": ["Kobo Gateway (macOS)", "Nix Flake"]
  },
  "factory": { "finishCommand": "make factory/finish" }
}
```

| Key | Required | Meaning |
|---|---|---|
| `repoId` | yes | Repo id passed to the board's `createTask`/`listTasks`. |
| `defaultBranch` | no | Default `main`. |
| `board.getTask`, `board.moveTask`, `board.commentTask` | yes | Board tool names the skills call. |
| `board.listTasks`, `board.createTask`, `board.updateTask` | for `refine-*` | Needed to search, slice and rewrite tasks. |
| `labels.types`, `labels.scopes` | yes | Allowed labels. `fallbackScope` is used when no scope fits. |
| `priorityRule` | yes | One line telling `refine-*` how to choose p0/p1/p2. |
| `areas[]` | yes | One entry per changed area: `name`, `paths` (globs), `gates`. |
| `areas[].gates` | yes | Command per gate: `lint`, `test`, `coverage`, `build`, `docs`. Omit a gate the area lacks; a listed gate always runs. |
| `dod.commands` | no | Repo-wide commands `dod` runs after the area gates (e.g. the repo's full local CI). |
| `dod.ciOnly` | no | CI checks no local command covers; `dod` lists them as `not run` so a local pass is not mistaken for full coverage. |
| `autoMerge` | no | `never`: agents never arm auto-merge or merge; every PR waits for the owner's review. Absent: `ship-pr`'s size rule decides. |
| `prWaitCommand` | no | Overrides the bundled `skills/finish-task/scripts/pr_wait.sh <pr> [merged\|mergeable]`, which waits for the PR's checks, then its merge. |
| `worktreeRoot` | no | Where `task-worktree` puts this repo's worktrees; `~` and `{repo}` expand, relative paths are from the repo root. Default `<parent of the main checkout>/_worktrees/<repo>` (e.g. `~/github/_worktrees/tools`). |
| `decisionLog` | no | Path of the decision log `capture-context` appends to (`~` expands). Absent: it writes to the plan or doc the session is working from. |
| `factory.finishCommand` | no | Single command that runs every gate offline and prints the `Checks:` line. If absent, the skill runs each area's gates itself. |
| `design.exemplar`, `design.go.lint`, `design.policy`, `design.cap` | for `design-review` | Adapter package showing the port pattern, the Go design lint command, a regex of raw policy names, the file line cap. |
| `design.ts.lint`, `design.arch` | no | TypeScript design lint command and structure-test command (e.g. type size), both run from the repo root. |

Every skill loads it through `repo-config` (`skills/repo-config/scripts/repo-config.sh <key> ...`): a
missing file, invalid JSON or a missing required key stops the skill with
`repo.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found` / `ambiguous`). From a multi-repo workspace folder it uses the single child repo whose config has every requested key and adds `_root` (its path).

## Enforcement

`hooks/hooks.json` adds a `PreToolUse` hook on Bash. In a repo with `.agents/repo.json` it blocks `git push` and `gh pr create` unless `HEAD` carries the stamp `dod` writes to `.git/dod-pass`; any new commit invalidates it. It is off under `FACTORY_JOB`.

## Factory jobs

When `FACTORY_JOB` is set, `finish-task` runs the gates offline, never calls
`gh` or the PR wait, and does not push: it commits, writes the outcome to
`$FACTORY_OUTCOME_PATH` (first line = PR title) and ends it with a single
`Checks: lint=pass, test=pass, ...` line the runner parses.

## Spikes

A spike is settled interactively during refinement and never moves to Ready.
`refine-task` and `refine-feature` keep spikes in Backlog / Needs you.
