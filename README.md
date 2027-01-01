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
/plugin install core@xdoubleu-skills
/plugin install session-ui@xdoubleu-skills
```

### OpenCode (skills + the core hooks as a plugin)

Install fresh from GitHub, globally:

```
npx skills add xdoubleu/skills -g -a opencode --skill '*'
opencode plugin add 'github:xdoubleu/skills#main::path:plugins/core'
```

The skills CLI writes `~/.agents/skills/` (OpenCode finds it by itself; update
with `npx skills update -g`). The plugin is `plugins/core`: its OpenCode port
(`opencode/server.js`) runs the same hooks as the Claude Code plugin — the
`dod` push gate, the doc-budgets edit check, the capture-context reminder and
the git-cleanup script — and a plugin added from the `main` branch follows it.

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
this repo — see `plugins/core/skills/skill-placement-review`.

## Plugins

- **core** — every portable skill and hook (skills are `core:<skill>`; index
  in `plugins/core/README.md`):
  - task lifecycle: `plan` (on request: a ~25-line plan in `plan-for-review.md`, then wait), `implement-work` (orchestrates a plan slice by slice: Opus writes failing tests, Sonnet implements, gates, read-only reviewers, `FOLLOWUPS.md`), `capture-context` (writes the user's added context and decisions down in the same turn), `dod` (every gate before a push, enforced by a `PreToolUse` hook), `start-task`, `finish-task`, `refine-task`, `refine-feature` for
    factory-board tasks, the git steps they wrap (`task-worktree`: fresh
    worktree off the default branch; `ship-pr`: rebase, push, PR, auto-merge
    policy (never by default), wait for CI in the foreground; a `Stop` hook
    blocks stopping on pending/red/conflicting PRs) and `git-cleanup` (a `SessionStart`
    hook plus a skill that prune merged worktrees and branches, squash merges
    included). Fully config-driven via `.agents/repo.json`
    (gates per area, board tool names, labels, auto-merge policy, PR wait
    command); schema in `plugins/core/README.md`. `FACTORY_JOB` mode is
    retained for when the factory returns; the legacy factory/runner is paused.
  - ops routines: `sentry-triage`, `postmortem`, `monitoring-sweep`,
    `dependabot-triage`, `red-pr-repair`, `mobile-review`, `posthog-ux-discovery`,
    `factory-retro`, `board-hygiene`, `prod-pentest`. Procedure lives here; tool
    names come from the `ops` block of `.agents/repo.json` and repo facts
    from the repo's `AGENTS.md` files; keys in `plugins/core/ops-routines.md`.
    A skill whose tools aren't configured stops. Invoke them manually: the
    scheduled routines are paused (deferred until the factory returns, or
    dropped for board hygiene).
  - agent hygiene: `session-retro` (reflects on a session's own
    tool-call/CI history and ships the smallest fix as its own PR when
    something real turns up), `skill-placement-review` (after creating or
    editing a skill anywhere: project-specific or marketplace).
  - `grilling`: vendored, unmodified copy of Matt Pocock's skill (MIT;
    licence and source commit in `plugins/core/skills/grilling/`).
  - doc budgets: per-file line budgets and a dead-path check for docs,
    with built-in defaults (optional `.agents/doc-budgets.json`); `PostToolUse` hook, OpenCode plugin
    and CI scripts (tag `doc-budgets-vX.Y.Z`). See `plugins/core/doc-budgets.md`.
- **session-ui** — Claude Code-only UI (an OpenCode equivalent would be a
  separate plugin). The `outbox` pane (`/outbox`: this session's worktrees, PRs
  with CI state, artifacts, board tasks and docs), a plan sidebar (shows
  `plan-for-review.md` when the `plan` skill writes it; `/plan-sidebar`), and
  the status line (model/effort, context %, 5h/7d limits,
  repo, every worktree the session visited, and a badge when the session's
  marketplace version is behind the clone or upstream) plus `setup-statusline`.
  A plugin can't register `statusLine`, so add it once to
  `~/.claude/settings.json` and run `setup-statusline` to link the script:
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
`core:skill-placement-review` skill to decide this each time a skill is
created or edited, anywhere.
