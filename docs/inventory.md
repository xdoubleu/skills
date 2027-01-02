# Inventory

Seven plugins, 28 skills. Consumers are the repos and harnesses that install
them: `wardcase` (via its `[[marketplace]]` config, which feeds every harness
and, when the factory runs, every unattended job), `tools.xdoubleu.com`, and
device configs (floating `xdoubleu-skills`). Per-repo usage is not recorded
here; the consumer's own config is the source of truth, so
`grep -r xdoubleu-skills` there.

Portable plugins:

| Plugin | Skills / hooks | What it does | Config it reads | Overlaps |
|---|---|---|---|---|
| `config` | `repo-config` | shared `.agents/repo.json` loader | none | none |
| `development` | `plan`, `implement-work`, `code-design`, `conventional-commits`, `capture-context`, `dod`, `start-task`, `finish-task`, `task-worktree`, `ship-pr`, `git-cleanup`, `session-retro` (+ SessionStart, PreToolUse and Stop hooks, OpenCode package) | coding/shipping loop: gates per area, Checks line, worktree, PR, foreground CI wait, prune merged branches, session retro | `.agents/repo.json` (`start`/`finish` only) | `finish-task` CI repair vs `red-pr-repair`; `session-retro` vs `factory-retro` |
| `product-analysis` | `refine-task`, `refine-feature`, `board-hygiene`, `factory-retro`, `posthog-ux-discovery`, `mobile-review`, `grilling` (vendored) | product specs, board/factory analysis, UX audits, round-by-round interview | board keys, `ops.tools.jobStats`, `ops.tools.analytics`, `ops.analyticsQueries`, `ops.web` | none |
| `operations` | `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`, `red-pr-repair`, `prod-pentest` | manual ops procedures; scheduled routines paused | `ops` block of `.agents/repo.json` plus the repo's `AGENTS.md` files | `red-pr-repair` vs `finish-task` CI repair |
| `skill-authoring` | `skill-placement-review`, `skill-evals` | skill placement and evals | none | none |
| `doc-budgets` | PostToolUse hook, OpenCode package, CI scripts | per-file line budgets, dead-path check | built-in defaults; optional `.agents/doc-budgets.json` | none |

Claude Code-only plugin:

| Plugin | Skills / hooks | What it does |
|---|---|---|
| `session-ui-claude` | `setup-statusline` (+ SessionStart hook), `outbox` and `plan-sidebar` mods | Claude Code-only UI: status line, outbox pane, plan sidebar |

## Why `config`

`config` exists for the cross-plugin `repo-config` skill: every portable plugin
reads `.agents/repo.json` through `config:repo-config` (a script cannot be
called across plugins, and plugins install independently). Keeping it in a
hook-free shared plugin avoids duplicating the config loader or making
`operations`/`product-analysis` depend on `development` (which would install
its hooks).

The vendored `grilling` skill lives in `product-analysis`, where `refine-task`
and `refine-feature` use it.

## Known risks

- **Skills that stop when unconfigured** (the ops routines) are safe by design.
- **Harness coverage.** OpenCode gets the hooks through each hook-owning
  plugin's own package: `plugins/development/opencode/server.js` (the `dod`
  push gate, the capture-context reminder, git-cleanup and the PR stop guard)
  and `plugins/doc-budgets/opencode/server.js` (doc budgets). Skills reach
  OpenCode via `npx skills add`; the plugins via `opencode plugin add`.
- **Plugin coupling.** `operations` calls `product-analysis:refine-task` and
  `development:dod`, so it needs `config`, `product-analysis` and `development`
  too. `product-analysis` needs `config`.
- **One plugin, one switch.** Enabling a plugin turns on all its hooks
  (development's git-cleanup, `dod` push gate and PR Stop guard; doc-budgets'
  edit hook); there is no per-hook opt-out.

## Third-party skills

Only `grilling` is vendored: it is the one third-party skill a consumer's docs
reference (`mattpocock-skills:grilling` in `tools.xdoubleu.com`'s CLAUDE.md), and
`refine-task` and `refine-feature` also say "grill". It lives in
`plugins/product-analysis/skills/grilling`, unmodified, with the upstream MIT licence and source
commit (`bbadaa63`) recorded there. No other `mattpocock-skills` or
`claude-plugins-official` skill is referenced by any doc we can see.
