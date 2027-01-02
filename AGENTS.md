# AGENTS.md

A marketplace of Claude Code plugins (`plugins/<name>/`, listed in `.claude-plugin/marketplace.json`), also installable with `npx skills add xdoubleu/skills`. Skills must stay generic: anything repo-specific comes from the consuming repo's config.

Skills must work in both Claude Code and OpenCode: use plain shell (`git`, `gh`) and MCP tools, never a Claude Code-only tool (`EnterWorktree`, `ToolSearch`, `Monitor`, …), and call a skill's scripts by a path relative to its `SKILL.md` (`scripts/…`; the agent resolves it against the skill's folder), never through `${CLAUDE_PLUGIN_ROOT}`. `plugins/claude-session-ui` (mods, status line) is Claude Code UI and exempt; anything for OpenCode's UI goes in a separate plugin.

## Gates

```bash
make lint   # JSON parses; shell scripts are executable and shellcheck-clean
make test   # shell scripts parse; marketplace.json lists exactly plugins/*, names match
make docs   # every SKILL.md has frontmatter whose name is its directory, plus a description
make check  # all three
```

CI runs them on every PR; `ci-pass` is the required check. `flake.nix` supplies their tools (`nix develop`); factory jobs, when the factory runs, use its dev shell.

## Adding a plugin

Create `plugins/<name>/.claude-plugin/plugin.json` with `"name": "<name>"`, add it to `marketplace.json` with `"source": "./plugins/<name>"`, and run `make check`.
