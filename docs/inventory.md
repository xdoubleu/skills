# Inventory

Nine plugins, 20 skills. Consumers are the repos and harnesses that install them:
`wardcase` (via its `[[marketplace]]` config, which feeds every harness and every
unattended factory job), `tools.xdoubleu.com`, and device configs (floating
`xdoubleu-skills`). Per-repo usage is not recorded here; the consumer's own config is
the source of truth, so `grep -r xdoubleu-skills` there.

| Plugin | Skills / hooks | What it does | Config it reads | Overlaps |
|---|---|---|---|---|
| git-task-flow | `task-worktree`, `ship-pr` | fresh worktree off main; rebase, push, PR, auto-merge, watch CI | none | `task-lifecycle` start/finish wrap these |
| task-lifecycle | `start-task`, `finish-task`, `refine-task`, `refine-feature` | board-task flow, gates per area, Checks line | `.claude/repo.config.json` | `refine-task` vs `github-issue-triage:refine-issue` (board vs GitHub issues) |
| github-issue-triage | `refine-issue`, `issue-triage` | single-issue refinement, bulk triage | `.claude/github-triage.config.json` | `refine-task`, `refine-feature` |
| ops-routines | `sentry-triage`, `dependabot-triage`, `monitoring-sweep`, `postmortem`, `posthog-ux-discovery`, `mobile-review`, `factory-retro`, `red-pr-repair` | unattended ops routines | `ops` block of `.claude/repo.config.json` | `factory-retro` vs `session-retro`; `red-pr-repair` vs `finish-task` CI repair |
| session-retro | `session-retro` | per-session inefficiency retro | none | `factory-retro` (job-level, not session-level) |
| git-cleanup | `git-cleanup`, SessionStart hook | prune merged worktrees/branches | none | none |
| skill-lifecycle | `skill-placement-review` | project-local vs marketplace placement | none | none |
| session-hygiene | `setup-statusline`, hooks | status line, compact nudges | none | none |
| doc-budgets | PostToolUse hook, OpenCode port, CI scripts | per-file line budgets, dead-path check | `.claude/doc-budgets.json` | none |

## Known risks

- **ops-routines are thin.** The eight skills are 15 lines each, written from task
  descriptions and never diffed against the repo-local originals they replace (T-747).
  Until that comparison is done, a consumer should keep its local copy next to the
  marketplace one, not delete it.
- **Skills that stop when unconfigured** (`ops-routines`) are safe by design; skills
  that bootstrap their config interactively (`refine-issue`) cannot run unattended.
- **Harness coverage.** Hooks are Claude Code only. Only `doc-budgets` has an OpenCode
  port; every other plugin's hooks do nothing under OpenCode. Skills reach OpenCode via
  `npx skills add`.

## Third-party skills

Only `grilling` is vendored: it is the one third-party skill a consumer's docs
reference (`mattpocock-skills:grilling` in `tools.xdoubleu.com`'s CLAUDE.md), and
`refine-task` and `refine-feature` also say "grill". It lives in `plugins/grilling`,
unmodified, with the upstream MIT licence and source commit (`bbadaa63`) recorded
there. No other `mattpocock-skills` or `claude-plugins-official` skill is referenced
by any doc we can see.

Follow-up (consumer repos, not this one): replace the `mattpocock-skills` and
`claude-plugins-official` plugins in repo settings and device configs with
`grilling@xdoubleu-skills`.
