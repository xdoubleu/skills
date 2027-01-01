# Inventory

Two plugins, 28 skills. Consumers are the repos and harnesses that install them:
`wardcase` (via its `[[marketplace]]` config, which feeds every harness and, when
the factory runs, every unattended job), `tools.xdoubleu.com`, and device configs
(floating `xdoubleu-skills`). Per-repo usage is not recorded here; the consumer's own
config is the source of truth, so `grep -r xdoubleu-skills` there.

`core` holds every portable skill (formerly the `task-lifecycle`, `agent-hygiene`,
`ops-routines`, `grilling` and `doc-budgets` plugins); its areas:

| Area (in `core`) | Skills / hooks | What it does | Config it reads | Overlaps |
|---|---|---|---|---|
| task lifecycle | `plan`, `implement-work`, `capture-context`, `dod`, `start-task`, `finish-task`, `refine-task`, `refine-feature`, `task-worktree`, `ship-pr`, `git-cleanup`, `repo-config` (+ SessionStart, PreToolUse and Stop hooks) | board-task flow, gates per area, Checks line; worktree, PR, foreground CI wait with Stop guard; prune merged branches | `.agents/repo.json` (`start`/`finish`/`refine` only) | `finish-task` CI repair vs `red-pr-repair` |
| agent hygiene | `session-retro`, `skill-placement-review`, `skill-evals` | per-session retro, skill placement, skill evals | none | `session-retro` vs `factory-retro` (session, not job) |
| ops routines | `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`, `factory-retro`, `board-hygiene`, `prod-pentest` | manual ops procedures; scheduled routines paused (factory paused; board hygiene dropped) | `ops` block of `.agents/repo.json` plus the repo's `AGENTS.md` files | `factory-retro` vs `session-retro`; `red-pr-repair` vs `finish-task` CI repair |
| grilling | `grilling` (vendored) | round-by-round interview | none | none |
| doc budgets | PostToolUse hook, OpenCode plugin, CI scripts | per-file line budgets, dead-path check | built-in defaults; optional `.agents/doc-budgets.json` | none |

| Plugin | Skills / hooks | What it does |
|---|---|---|
| session-ui | `setup-statusline` (+ SessionStart hook), `outbox` and `plan-sidebar` mods | Claude Code-only UI: status line, outbox pane, plan sidebar |

## Known risks

- **Skills that stop when unconfigured** (the ops routines) are safe by design.
- **Harness coverage.** OpenCode gets the same core hooks through the core plugin's
  OpenCode package (`plugins/core/opencode/server.js`): the `dod` push gate, doc
  budgets, the capture-context reminder and git-cleanup. Skills reach OpenCode via
  `npx skills add`; the plugin via `opencode plugin add`.
- **One plugin, one switch.** Enabling `core` turns on all its hooks (git-cleanup,
  the `dod` push gate, the doc-budgets edit hook); there is no per-area opt-out.

## Third-party skills

Only `grilling` is vendored: it is the one third-party skill a consumer's docs
reference (`mattpocock-skills:grilling` in `tools.xdoubleu.com`'s CLAUDE.md), and
`refine-task` and `refine-feature` also say "grill". It lives in
`plugins/core/skills/grilling`, unmodified, with the upstream MIT licence and source
commit (`bbadaa63`) recorded there. No other `mattpocock-skills` or
`claude-plugins-official` skill is referenced by any doc we can see.

Follow-up (consumer repos, not this one): replace the `mattpocock-skills` and
`claude-plugins-official` plugins in repo settings and device configs with
`core@xdoubleu-skills` (`core:grilling`).
