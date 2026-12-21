# Repo structure

```
plugins/<plugin>/
  .claude-plugin/plugin.json   name = directory, no version
  README.md                    what the plugin does; its config schema, if any
  skills/<skill>/
    SKILL.md                   frontmatter name = directory
    scripts/                   code this skill runs (.sh, .mjs, .js)
    <data files>               templates and queries it reads (.sql, …)
  scripts/                     code only hooks run, owned by no skill
  hooks/hooks.json             commands as "${CLAUDE_PLUGIN_ROOT}/<path>"
  tests/run.sh                 the plugin's own tests, run by `make check`
```

- A script lives in the `scripts/` folder of the one skill that runs it, even when a
  hook runs it too. A skill calls it as `${CLAUDE_PLUGIN_ROOT}/skills/<skill>/scripts/<file>`.
- The plugin-level `scripts/` is only for code no skill runs (a hook's own helper).
- Another plugin's script is never called by path: invoke its skill
  (`<plugin>:<skill>`) instead, since plugins install independently.
- Portable skills all live in `plugins/core`; a separate plugin is only for one
  harness (`plugins/claude-code-ui`). `core` may have several `tests/*.sh`;
  `tests/run.sh` runs them all.
- Repo config is read through `core:repo-config`, never by a skill's own
  prose; the file is `.agents/repo.json` in the consuming repo.

`make check` enforces the layout: no code file sits directly in `skills/<skill>/`, and
every script a hook runs exists.
