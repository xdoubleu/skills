# Inventory

Six plugins, 19 skills. Consumers are the repos and harnesses that install them:
`wardcase` (via its `[[marketplace]]` config, which feeds every harness and every
unattended factory job), `tools.xdoubleu.com`, and device configs (floating
`xdoubleu-skills`). Per-repo usage is not recorded here; the consumer's own config is
the source of truth, so `grep -r xdoubleu-skills` there.

| Plugin | Skills / hooks | What it does | Config it reads | Overlaps |
|---|---|---|---|---|
| task-lifecycle | `plan`, `dod`, `start-task`, `finish-task`, `refine-task`, `refine-feature`, `task-worktree`, `ship-pr`, `git-cleanup`, `repo-config` (+ SessionStart and PreToolUse hooks) | board-task flow, gates per area, Checks line; worktree, PR, CI watch; prune merged branches | `.agents/repo.json` (`start`/`finish`/`refine` only) | `finish-task` CI repair vs `red-pr-repair` |
| agent-hygiene | `session-retro`, `skill-placement-review`, hooks | per-session retro, skill placement, compact nudges | none | `session-retro` vs `factory-retro` (session, not job) |
| claude-code-ui | `setup-statusline` (+ SessionStart hook), `plugin-authoring`, `outbox` and `plan-sidebar` mods | Claude Code-only UI: status line, outbox pane, plan sidebar | none | none |
| ops-routines | `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`, `factory-retro`, `board-hygiene`, `prod-pentest` | ops routines, interactive or unattended | `ops` block of `.agents/repo.json` plus the repo's `AGENTS.md` files | `factory-retro` vs `session-retro`; `red-pr-repair` vs `finish-task` CI repair |
| doc-budgets | PostToolUse hook, OpenCode port, CI scripts | per-file line budgets, dead-path check | built-in defaults; optional `.agents/doc-budgets.json` | none |

## Known risks

- **Skills that stop when unconfigured** (`ops-routines`) are safe by design.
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
