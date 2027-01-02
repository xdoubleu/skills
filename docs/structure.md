# Repo structure

```
plugins/<plugin>/
  .claude-plugin/plugin.json   name = directory, no version
  package.json                 OpenCode package (only hook-owning plugins)
  opencode/server.js           OpenCode (V2) port of the plugin's hooks
  opencode/run-hook.js         runs a hook script async, with a timeout
  README.md                    what the plugin does; its config schema, if any
  skills/<skill>/
    SKILL.md                   frontmatter name = directory
    scripts/                   code this skill runs (.sh, .mjs, .js)
    references/                documents, templates and queries it reads on demand
  scripts/                     code only hooks run, owned by no skill
  hooks/hooks.json             commands as "${CLAUDE_PLUGIN_ROOT}/<path>"
  evals/<case>/                behaviour evals (see policy.md); evals/bin/ their fakes
  tests/run.sh                 the plugin's own tests, run by `make check`
```

- Anything a skill reads besides `SKILL.md` lives in its `references/`, linked from
  `SKILL.md` with when to read it. Files expected at a fixed path (`LICENSE`,
  `agents/openai.yaml`) and vendoring notes stay where they are.
- Shared instructions, rules and references (e.g. repo config loading, tool-key
  resolution, repo facts, commit-message format) live in one skill; the other
  skills point to that skill by name (`<plugin>:<skill>`) or invoke it, never
  repeat the prose or use a file path, since a skill may be installed on its own.
  A reference several skills need stays in the one skill that owns it.
- A script lives in the `scripts/` folder of the one skill that runs it, even when a
  hook runs it too. A skill calls it as `${CLAUDE_PLUGIN_ROOT}/skills/<skill>/scripts/<file>`.
- The plugin-level `scripts/` is only for code no skill runs (a hook's own helper).
- Another plugin's script is never called by path: invoke its skill
  (`<plugin>:<skill>`) instead, since plugins install independently.
- Portable skills are split by domain: the shared config loader in `config`
  (`repo-config`), the coding/shipping loop in `development`, product/board/UX
  analysis and vendored `grilling` in `product-analysis`, ops routines in
  `operations`, skill authoring/evaluation in `skill-authoring`, and doc rules
  with their hook in `doc-budgets`. Hooks live in the plugin whose skills own
  their scripts; a hook-owning plugin ships its own OpenCode package. A
  Claude Code-specific plugin has `claude` in its name but does not start with
  `claude-` (`session-ui-claude`).
- Each plugin may have several `tests/*.sh`; its `tests/run.sh` runs them all.
  Behaviour evals live in the owning plugin's `evals/`.
- Repo config is read through `config:repo-config`, never by a skill's own
  prose; the file is `.agents/repo.json` in the consuming repo.
- Fast commit-time checks belong in the repo's real git pre-commit hook, not a
  `dod` config list; `dod` enforces area gates and full-local commands before push.

`make check` enforces the layout: no code file sits directly in `skills/<skill>/`,
every script a hook runs exists, and every plugin is listed in the marketplace,
README and tests.
