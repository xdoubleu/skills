# Repo structure

```
plugins/<plugin>/
  .claude-plugin/plugin.json   name = directory, no version
  package.json                 OpenCode package: exports the plugin's server part (core)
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
- A reference several skills need stays in the one skill that owns it; the others invoke
  that skill by name, never its file path, since a skill may be installed on its own.
- A script lives in the `scripts/` folder of the one skill that runs it, even when a
  hook runs it too. A skill calls it as `${CLAUDE_PLUGIN_ROOT}/skills/<skill>/scripts/<file>`.
- The plugin-level `scripts/` is only for code no skill runs (a hook's own helper).
- Another plugin's script is never called by path: invoke its skill
  (`<plugin>:<skill>`) instead, since plugins install independently.
- Portable skills all live in `plugins/core`; a separate plugin is only for one
  harness (`plugins/session-ui`). `core` may have several `tests/*.sh`;
  `tests/run.sh` runs them all.
- Repo config is read through `core:repo-config`, never by a skill's own
  prose; the file is `.agents/repo.json` in the consuming repo.

`make check` enforces the layout: no code file sits directly in `skills/<skill>/`, and
every script a hook runs exists.
