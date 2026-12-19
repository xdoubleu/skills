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
/plugin install task-lifecycle@xdoubleu-skills
/plugin install agent-hygiene@xdoubleu-skills
/plugin install doc-budgets@xdoubleu-skills
/plugin install ops-routines@xdoubleu-skills
/plugin install grilling@xdoubleu-skills
```

### Any other agent (skills only, via the skills CLI)

The skills CLI reads this repo's `.claude-plugin/marketplace.json` to
discover the plugin skills — no separate packaging needed. Install to the
agents you use (e.g. OpenCode reads the resulting `.agents/skills/`), then
keep them fresh with `npx skills update`:

```
npx skills add xdoubleu/skills -a opencode --skill ship-pr --skill task-worktree \
  --skill start-task --skill finish-task --skill session-retro
```

Hooks and commands are Claude Code plugin mechanics; other agents get the
skills only and wire their own enforcement (e.g. OpenCode plugins).

Maintain a persistent local clone at `~/github/skills` for editing
this repo — see `plugins/agent-hygiene/skills/skill-placement-review`.

## Plugins

- **agent-hygiene** — `session-retro` (reflects on a session's own
  tool-call/CI history and ships the smallest fix as its own PR when
  something real turns up), `skill-placement-review` (after creating or
  editing a skill anywhere: project-specific or marketplace), and the status
  line script (model/effort/context%/rate
  limits/worktree badge) plus the compact-idle hooks: a
  `systemMessage` nudge to `/compact` when idle with high context usage,
  and a hard `UserPromptSubmit` block past a context threshold until you
  do (the block emits `systemMessage` so it's visible on web/mobile, not
  just the CLI). A `PreCompact` + `SessionStart(compact)` hook clears the
  cached context percentage on every compaction — manual or auto — so the
  block and nudge don't keep firing on a pre-compaction reading that a
  status-line-less client (web, mobile) would never refresh.
  **Caveat:** a plugin can't register the top-level `statusLine`
  settings key for you — that still needs a one-time manual entry in your
  own `~/.claude/settings.json`:
  ```json
  "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" }
  ```
  pointing at a copy of `plugins/agent-hygiene/scripts/statusline.sh`
  (kept in sync by your own dotfiles install step). The hooks themselves
  (`hooks/hooks.json`) work automatically once the plugin is installed — no
  manual wiring needed for those.
- **task-lifecycle** — `start-task`, `finish-task`, `refine-task`, `refine-feature` for
  factory-board tasks, the git steps they wrap (`task-worktree`: fresh
  worktree off the default branch; `ship-pr`: rebase, push, PR, auto-merge,
  watch CI) and `git-cleanup` (a `SessionStart` hook plus a skill that prune
  merged worktrees and branches, squash merges included). Fully config-driven via `.claude/repo.config.json`
  (gates per area, board tool names, labels, PR wait command); schema in
  `plugins/task-lifecycle/README.md`. Runs offline under `FACTORY_JOB`.
- **ops-routines** — `sentry-triage`, `postmortem`, `monitoring-sweep`,
  `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`,
  `factory-retro`, `board-hygiene`, `prod-pentest`. Procedure lives here; tool
  names come from the `ops` block of `.claude/repo.config.json` and repo facts
  from the repo's `AGENTS.md` files; keys in `plugins/ops-routines/README.md`.
  A skill whose tools aren't configured stops.
- **grilling** — vendored, unmodified copy of Matt Pocock's `grilling` skill (MIT;
  licence and source commit in `plugins/grilling/`).
- **doc-budgets** — per-file line budgets and a dead-path check for docs,
  with built-in defaults (optional `.agents/doc-budgets.json`); `PostToolUse` hook, OpenCode port
  and CI scripts (tag `doc-budgets-vX.Y.Z`). See `plugins/doc-budgets/README.md`.

See `docs/inventory.md` for who uses what and `docs/policy.md` for the quality gates and versioning policy.

## Project-specific wrappers

A project that wants extra project-specific behavior on top of these
(e.g. this user's `tools.xdoubleu.com` repo, which layers its own tracking-
issue creation onto `task-worktree`, and its own lint/coverage/build/
auto-merge rules onto `ship-pr`) should keep a thin local skill in its own
`.claude/skills/` that calls into the installed plugin skill by name and
adds only the project-specific parts — not a full copy of the generic
mechanics. Use `agent-hygiene`'s `skill-placement-review` skill to decide
this each time a skill is created or edited, anywhere.
