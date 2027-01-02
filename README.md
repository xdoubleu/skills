# xdoubleu/skills

xdoubleu's personal agent-skills marketplace: generic skills/hooks that
aren't tied to any one project, so they can be installed once and reused
across repos instead of being copy-pasted (and drifting) into each
project's own skills directory. Consumed as a Claude Code plugin
marketplace, and as a plain skills source by any other agent through the
[skills CLI](https://skills.sh).

## Install

### Claude Code (plugins: skills + hooks + commands)

```
/plugin marketplace add xdoubleu/skills
/plugin install config@xdoubleu-skills
/plugin install development@xdoubleu-skills
/plugin install product-analysis@xdoubleu-skills
/plugin install operations@xdoubleu-skills
/plugin install skill-authoring@xdoubleu-skills
/plugin install doc-budgets@xdoubleu-skills
/plugin install session-ui-claude@xdoubleu-skills
```

`config` is the shared config loader (`config:repo-config`) that the other
portable plugins need. `product-analysis` files tasks through its own
`refine-task`; `operations` calls `product-analysis:refine-task` and
`development:dod`. `development`'s `finish-task`/`dod` call its own
`session-retro`.

### OpenCode (skills + hooks as plugins)

Install fresh from GitHub, globally:

```
npx skills add xdoubleu/skills -g -a opencode --skill '*'
opencode plugin add 'github:xdoubleu/skills#main::path:plugins/development'
opencode plugin add 'github:xdoubleu/skills#main::path:plugins/doc-budgets'
```

The skills CLI writes `~/.agents/skills/` (OpenCode finds it by itself; update
with `npx skills update -g`). The hook-owning plugins ship their own OpenCode
packages: `development` runs the `dod` push gate, the capture-context reminder,
git-cleanup and the PR stop guard; `doc-budgets` runs the doc-budgets edit check.
A plugin added from the `main` branch follows it.

### Any other agent (skills only, via the skills CLI)

The skills CLI reads this repo's `.claude-plugin/marketplace.json` to
discover the plugin skills — no separate packaging needed. Install to the
agents you use, then keep them fresh with `npx skills update`:

```
npx skills add xdoubleu/skills -a <agent> --skill '*'
```

Hooks and commands are Claude Code plugin mechanics; OpenCode gets them
through the plugin above, and other agents only get the skills.

Maintain a persistent local clone at `~/github/skills` for editing
this repo — see `plugins/skill-authoring/skills/skill-placement-review`.

## Plugins

- **config** — shared config loader (skills are `config:<skill>`):
  - `repo-config` loads and validates `.agents/repo.json` for every other
    plugin; schema in `plugins/config/README.md`.
- **development** — the coding and shipping loop (skills are
  `development:<skill>`; index in `plugins/development/README.md`):
  - `plan` (on request: a ~25-line plan in `plan-for-review.md`, then wait),
    `implement-work` (orchestrates a plan slice by slice: Opus writes failing
    tests, Sonnet implements, gates, read-only reviewers, `FOLLOWUPS.md`),
    `code-design`, `conventional-commits`, `capture-context`, `dod` (gates
    before a push, enforced by a `PreToolUse` hook), `start-task`, `finish-task`, `task-worktree`,
    `ship-pr` (rebase, push, PR, auto-merge policy (never by default), wait for
    CI in the foreground; a `Stop` hook blocks stopping on pending/red PRs),
    `git-cleanup`, and `session-retro`. Fully config-driven via
    `.agents/repo.json`; schema in `plugins/config/README.md`. `FACTORY_JOB` mode
    is retained for when the factory returns; the legacy factory/runner is
    paused.
- **product-analysis** — product, board and UX analysis (skills are
  `product-analysis:<skill>`): `refine-task`, `refine-feature`, `board-hygiene`,
  `factory-retro`, `posthog-ux-discovery`, `mobile-review`, plus `grilling`
  (vendored, unmodified copy of Matt Pocock's skill, MIT; licence and source
  commit in `plugins/product-analysis/skills/grilling/`). Config keys in
  `plugins/product-analysis/README.md`.
- **operations** — manual ops procedures (skills are `operations:<skill>`):
  `sentry-triage`, `postmortem`, `monitoring-sweep`, `dependabot-triage`,
  `red-pr-repair`, `prod-pentest`. Procedure and keys in
  `plugins/operations/operations.md`. A skill whose tools aren't configured
  stops. Scheduled routines are paused.
- **skill-authoring** — skill authoring and evaluation (skills are
  `skill-authoring:<skill>`): `skill-placement-review`, `skill-evals`.
- **doc-budgets** — per-file line budgets and a dead-path check for docs, with
  built-in defaults (optional `.agents/doc-budgets.json`); `PostToolUse` hook,
  OpenCode package and CI scripts (tag `doc-budgets-vX.Y.Z`). See
  `plugins/doc-budgets/doc-budgets.md`.
- **session-ui-claude** — Claude Code-only UI (an OpenCode equivalent would be a
  separate plugin). The `outbox` pane (`/outbox`), a plan sidebar (shows
  `plan-for-review.md` when the `plan` skill writes it; `/plan-sidebar`), a
  follow-ups sidebar, and the status line plus `setup-statusline`. A plugin
  can't register `statusLine`, so add it once to `~/.claude/settings.json` and
  run `setup-statusline` to link the script:
  ```json
  "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" }
  ```

See `docs/structure.md` for the plugin and skill layout, `docs/inventory.md` for who uses what and `docs/policy.md` for the quality gates and versioning policy.

## Project-specific behavior

Skills here stay generic; a repo supplies its specifics through
`.agents/repo.json` (gates per area, labels, board tool names, ops settings,
`autoMerge`, `decisionLog`) and its own docs/`AGENTS.md`. Do not copy or wrap
these skills in a project's `.claude/skills/`: OpenCode gets skills and hooks
only from the marketplace, with no local copies, and repo-specific wrappers
like the old `tools.xdoubleu.com` ones are gone. If a skill needs a new knob,
add it to the marketplace skill and read it from config. Use
`skill-authoring:skill-placement-review` skill to decide this each time a skill is
created or edited, anywhere.
