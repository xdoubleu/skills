# core

Shared portable foundations for this marketplace (skills are `core:<skill>`):

- `repo-config` — loads and validates `.agents/repo.json` for every other plugin.
  Other plugins call `core:repo-config`; it owns no repo-specific behavior.
- `grilling` — vendored, unmodified copy of Matt Pocock's skill (MIT; licence and
  source commit in `skills/grilling/`).

Install with `/plugin install core@xdoubleu-skills`. It has no hooks and no
OpenCode package; the hook-owning plugins ship their own. `core` exists so that
other plugins can call one shared config loader (`core:repo-config`) by skill
name instead of duplicating its script or depending on a domain plugin (which
would install that plugin's hooks).

## Config: `.agents/repo.json`

Every portable plugin reads this file through `core:repo-config`
(`skills/repo-config/scripts/repo-config.sh <key> ...`): a missing file, invalid
JSON or missing required key stops the skill with
`repo.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found` /
`ambiguous`). From a multi-repo workspace folder it uses the single child repo
whose config has every requested key and adds `_root` (its path).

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
| `dod.pushGate` | no | `local` (default): before pushing, `dod` runs matching area gates and `dod.commands`. `ci`: before pushing, `dod` runs matching area gates only; hosted CI runs the full gate, unless a changed file matches `dod.fullLocalPaths`. Fast commit-time checks belong in the repo's own git pre-commit hook. |
| `dod.fullLocalPaths` | no | Shell-case globs (same as `areas[].paths`) for CI, workflow, build, tooling or infra config. Under `pushGate: ci`, any changed file matching promotes `dod.commands` to required local commands (`dod-plan.sh` sets `fullLocal: true`), unless it also matches `dod.fullLocalSkipPaths`. |
| `dod.fullLocalSkipPaths` | no | Shell-case globs for hosted-runtime-only changes (e.g. GitHub Actions workflow/CD orchestration) that must stay delegated to hosted CI even under `fullLocalPaths`; `dod-plan.sh` reports them in `fullLocalSkipMatches` and still runs matching area gates. Do not use for code, build, tooling or infra changes a local gate covers. |
| `dod.commands` | without `areas`, or as full gate | Repo-wide commands `dod` runs after any area gates in `local` mode, or when `fullLocalPaths` matches under `ci`; otherwise the full hosted gate in `ci` mode (e.g. `make ci`). |
| `dod.ciOnly` | no | CI checks no local command covers; `dod` lists them as `not run` (or `delegated to CI`) so a local pass is not mistaken for full coverage. |
| `dod.ciCheck` | no | Name of the required hosted aggregate check (e.g. `ci-pass`) named in `dod`'s CI-first report. |
| `autoMerge` | no | Absent or `never`: agents never arm auto-merge or merge; every PR waits for the owner's review (the default). `allow`: the repo explicitly allows auto-merge, and `ship-pr`'s size rule (or the repo's own criteria) decides. Never override Renovate's own auto-merge setting. |
| `prWaitCommand` | no | Overrides the bundled `development:ship-pr` script `skills/ship-pr/scripts/pr_wait.sh <pr> [merged\|mergeable]`, which waits for the PR's checks, then its merge (default `mergeable`: green and conflict-free, for review without auto-merge). |
| `worktreeRoot` | no | Where `task-worktree` puts this repo's worktrees; `~` and `{repo}` expand, relative paths are from the repo root. Default `<parent of the main checkout>/_worktrees/<repo>` (e.g. `~/github/_worktrees/tools`). |
| `decisionLog` | no | Optional path of the decision log `capture-context` appends to (`~` expands). Absent: `capture-context` writes to the plan or doc the session is already working from and says so; it never invents a path. |
| `factory.finishCommand` | no | Single command that runs every gate offline and prints the `Checks:` line. If absent, the skill runs each area's gates itself. |

Ops keys live with `operations` (`operations/operations.md`); board, factory and
UX-audit keys live with `product-analysis` (`product-analysis/README.md`).

## Tests

`bash plugins/core/tests/run.sh` (run by `make check`).
