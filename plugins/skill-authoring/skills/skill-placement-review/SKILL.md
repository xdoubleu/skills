---
name: skill-placement-review
description: Run after creating a new Claude Code skill, or substantially editing an existing one, in ANY project. Decides whether the skill belongs only in that project's .claude/skills/, should move to (or update) the xdoubleu/skills marketplace, or is a project-specific wrapper around an existing marketplace plugin that needs to stay in sync with it. Use whenever the user asks "should this be a skill", "add a skill", "should this go in the marketplace", or right after any SKILL.md is written or edited.
---

# Skill Placement Review

A skill's *content* isn't the only thing worth getting right — where it
*lives* matters just as much, because a project-specific skill that's
secretly generic just drifts and gets copy-pasted, and a marketplace plugin
that's secretly project-specific breaks the moment someone else installs
it. Run this review every time a skill is created or meaningfully edited,
anywhere — not just in `xdoubleu/skills` itself.

## The marketplace

`xdoubleu/skills` (public GitHub repo) is the one place generic,
cross-project skills/hooks live. On this setup (Claude Code and OpenCode),
OpenCode gets skills and hooks only from the marketplace — no local copies —
and repo specifics come from config (`.agents/repo.json`) and the repo's docs.
Maintain a persistent local clone at `~/github/skills` — clone it there if it
isn't present yet (`gh repo clone xdoubleu/skills ~/github/skills`); don't do
marketplace edits in a throwaway scratch directory, since that work needs to
survive past the current session.

## Step 0 — Check for existing reuse first

Before writing a new skill's content — not just after, when deciding where
it lives — check whether an existing skill from a trusted source already
covers the need, in whole or in part:

- List the plugins/skills already installed from known marketplaces (the
  personal `xdoubleu/skills` marketplace and the official
  `claude-plugins-official` marketplace) and skim their descriptions for
  overlap with what's being built.
- **Full overlap** — an existing skill already does this: use/invoke it
  instead of writing a new one. Don't create a duplicate just because it
  wasn't top of mind.
- **Partial overlap** — an existing skill covers part of the need: prefer
  composing (the new skill invokes the existing one for that part) over
  re-implementing it. This is the same delegation pattern already used
  throughout these plugins — e.g. `start-task` invokes `task-worktree` rather
  than reimplementing worktree mechanics.
- **No overlap**: write the new skill for the part with no existing
  coverage, then continue to Step 1 to decide where it belongs.

"Trusted source" means a marketplace already known to the user (already in
`extraKnownMarketplaces`, or the official `claude-plugins-official`
marketplace) — not an arbitrary skill found on the web with no way to
verify its provenance or quality.

## Step 1 — Decide: project-specific, or marketplace-worthy?

Ask of the new/edited skill:

- Does it hardcode a repo name, org/repo slug, project-board number, domain
  name, file path, or build command that only exists in this one project?
- Does it assume this project's own tooling (a specific Makefile target, a
  specific MCP tool only this project's server exposes, a specific CI
  workflow)?
- Would a reasonable person copy-pasting it into an unrelated repo need to
  rewrite more than a config value or two?

**If yes to any of these** — it's project-specific. On a generic project it
can stay in that project's own `.claude/skills/` (Claude Code only). But do
not keep local copies of marketplace skills: for repos that use OpenCode (or
the marketplace in general), make the behavior config-driven in
`.agents/repo.json` or move the generic part into the marketplace — local
`.claude/skills/` wrappers are not loaded by OpenCode. Nothing to do in the
marketplace for a genuinely project-only skill. (It's still worth checking
whether it *could* be split into a generic core plus repo config — see Step 3
— but don't force a split that isn't there yet.)

**If no to all of these** — it's marketplace-worthy. Prefer designing it to
be config-driven (read a small JSON/YAML file at a conventional path in the
consuming project, falling back to asking the user and writing that file on
first use) over parameterizing every value inline — see
`config`'s `.agents/repo.json` convention for the pattern to
copy. Continue to Step 2.

## Step 2 — Add or update the plugin in the marketplace

In the `~/github/skills` checkout:

1. `git pull` first — don't work from a stale clone.
2. New portable skill: put it in the functional plugin that owns it in this
   marketplace (`plugins/development`, `plugins/product-analysis`,
   `plugins/operations`, `plugins/skill-authoring`, the shared `plugins/config`,
   or `plugins/doc-budgets` for doc rules). Skills that work in both Claude Code
   and OpenCode stay portable; only a harness-specific skill (Claude Code UI)
   gets its own plugin: `plugins/<name>/.claude-plugin/plugin.json` plus an
   entry in `.claude-plugin/marketplace.json`'s `plugins` array. A new plugin
   needs its own README and, if it has hooks, its own OpenCode package; a skill
   in one plugin invokes another plugin's skill as `<plugin>:<skill>`, never
   its script path.
3. Change to an existing plugin's skill: just edit the file in place.
   `plugin.json` intentionally has no `version` field, so updates are
   picked up automatically from the new commit SHA — no manifest bump
   needed. Only touch `marketplace.json` when adding a brand-new plugin
   entry, not for content-only edits to an existing one.
4. Update `README.md`'s plugin list if a plugin was added or its shape
   changed enough that the one-line description there is now wrong.
5. Commit on a branch with a Conventional Commit message
   (`<type>[(<scope>)]: <summary>`, e.g. `feat(skills): add ...`), run
   `make check`, open a PR and watch CI to green;
   `ci-pass` is the required check and nothing auto-merges, so wait for the
   owner's review. Never push directly to `main`.

## Step 3 — Keep repo-specific behavior in config, not a local wrapper

If the skill came from a project that needs project-specific behavior on top
(particular lint/build commands, labels, board tools, an auto-merge policy,
etc.):

- For this owner's repos, do not create `.claude/skills/` wrappers or copies
  of marketplace skills (the old `tools.xdoubleu.com` wrapper pattern is
  gone): put the repo specifics in `.agents/repo.json` and the repo's docs,
  and extend the generic marketplace skill to read a config key when it needs
  a new knob.
- A project's own local skill only makes sense for behavior that is genuinely
  project-only and only needed in Claude Code; OpenCode will not see it.
- Make sure the project's own `.claude/settings.json` declares the
  marketplace and the plugin in `extraKnownMarketplaces`/`enabledPlugins`
  so any contributor gets it without manual setup, and that OpenCode installs
  the plugin/skills from the marketplace.
- If a config-driven plugin needs a config file in that project (e.g.
  `.agents/repo.json`), create/update it with that project's real values.

If the skill being edited **already** wraps a marketplace plugin, check for
drift both directions:

- Did this edit re-implement something the plugin already does generically?
  If so, move that logic into the plugin (Step 2) or into repo config instead
  of duplicating it in a local wrapper.
- Did this edit reveal the plugin is missing something every consumer would
  want (not just this one project)? If so, that belongs in the plugin
  itself, not as a project-only patch.

## Notes

- This review is about placement, not skill-writing mechanics (structure,
  description tuning, frontmatter) — pair with `skill-creator` for that.
- A skill can legitimately stay project-specific forever — most should.
  Don't force genericization on something that only makes sense for one
  project; a bad abstraction is worse than a duplicated skill.
- `xdoubleu/skills` is a personal marketplace, not a public-facing
  product — there's no obligation to keep every plugin polished for
  strangers, just correct and current for the projects that consume it.
