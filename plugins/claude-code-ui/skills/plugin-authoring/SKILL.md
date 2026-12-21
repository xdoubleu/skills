---
name: plugin-authoring
description: Make, change or debug a Claude Code mod — a plugin whose hooks module changes Claude Code's interface or behaviour (a pane beside the chat, a row above the prompt, the spinner, a toast, a slash command, a backdrop or theme, a hook on tool calls). Use when asked to "make a mod", add a pane/panel/band/command/toast to Claude Code, or fix a mod or its hooks module that does nothing.
---

# Plugin authoring (mods)

Written from the public docs (code.claude.com/docs/en/plugins/mods/…) and the mods in this plugin and in `anthropics/claude-plugins-official`. Needs Claude Code v2.1.287+. Claude Code only.

## What a mod is

A plugin whose `hooks/hooks.json` has a `modules` key. The module exports `register(on, options)`; each `on(event, [filter], hook)` registers a hook `($, e, next)`:

- `$` — the mods API (`$.ui`, `$.fs`, …). `e` — the event's data. `next(e)` — pass on to other mods, then Claude Code's default.
- Observe: do work, `return next(e)`. Answer: return your own result without `next`. Rewrite: `next({ ...e, … })`. Refuse (gating events like `tool.call`): `return { deny: reason }`.
- `options` holds the manifest's `userConfig` values.

## Layout

```text
my-mod/
├── .claude-plugin/plugin.json   # optional "types": "./types/index.d.ts"
├── hooks/
│   ├── hooks.json               # { "modules": ["./register.tsx"], "hooks": { …settings hooks… } }
│   └── register.tsx             # .js/.ts/.tsx/… ES module, no build step
├── types/index.d.ts             # declares PluginState for $.state / atom()
└── tests/*.test.ts              # run by `claude plugin test`
```

`hooks.json` can hold both `modules` and ordinary shell `hooks` (see this plugin's own `hooks/hooks.json`). The docs say one module path; this plugin lists two (`outbox.tsx`, `plan-sidebar.tsx`) and both load.

## API seen in real mods

Events: `session.start`, `session.attach`/`detach`/`append`, `prompt.submit`, `turn.start`, `turn.complete`, `tool.call`, `agent.spawn`, `command.run` (filter `{ command }`), `ui.render` (filter `{ component, requestId? }`), `ui.close`, `engine.create`, `telemetry.log` (needs filter `{ to: 'collector' }`).

Render sites (`e.component`): `Pane`, `AbovePrompt`, `PromptHint`, `Spinner` (rewrite `props.suffix`), `Placed` (terminal transcript row), `Backdrop` (Desktop only), plus `UserMessage`, `AssistantMessage`, `ToolUse`, `ToolResult`, `SessionMode`, and newer `BesidePrompt`/`Underlay`. Elements come from `$.ui.resolve(e)`: `Box`, `Text`, `Link`, `Button`, `Code`, `Input`, `Select`, `Svg`, `Image`, `Raster`.

`$` namespaces used: `command.register`, `ui.open/close/place/toast/status/log/invalidate/resolve/backdrop`, `fs.read/write/exists/stat/list`, `store.get/set/delete/keys` (cross-session JSON, 4 MiB), `process.run([...argv], { cwd, timeoutMs })`, `session.cwd/id/root/repo/surfaces/version/messages`, `clock.every/after/now/sleep`, `theme.set/clear`, `env.get`, `settings.read`, `prompt.submit/fill`, `turn.abort`, `agent.list`, `http.fetch`, `model.complete`. Session state: `atom()` + `read`/`update` from `'claude-code'`, declared in `types/index.d.ts`.

The full, exact list for your build is the generated `.claude-plugin/types/claude-code/index.d.ts` (search `'tool.call'`, `ui: {`, `AbovePrompt:`), or the public `anthropics/claude-code` repo at `mods/types/claude-code.d.ts`. Check names there; don't guess.

## Minimal example (from `hooks/plan-sidebar.tsx`, trimmed)

```tsx
import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

const planPath = atom({ plugin: 'claude-code-ui', key: 'plan' } as const, '', { shape: 'plan-1' })

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'plan-sidebar', description: 'Show the current plan' })
    return next(e)
  })
  on('command.run', { command: 'plan-sidebar' }, async $ => {
    await $.ui.open({ id: 'plan', title: 'Plan for review' })
    return { text: 'Plan pane opened.' }
  })
  on('tool.call', async ($, e, next) => {
    const ran = await next(e)                       // run the tool first
    const file = (e as { file_path?: unknown }).file_path
    if (!ran.isError && e.tool === 'Write' && typeof file === 'string' && file.endsWith('/plan-for-review.md'))
      await update($, planPath, () => file)
    return ran
  })
  on('ui.render', { component: 'Pane', requestId: 'plan' }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const path: string = await read($, planPath)
    const body = path ? await $.fs.read(path).catch(() => '') : ''
    return body ? <Box flexDirection="column">{body.split('\n').map(l => <Text>{l}</Text>)}</Box>
                : <Text dimColor>No plan yet.</Text>
  })
}
```

## Rules static analysis enforces

- Write every call in full (`$.fs.read(…)`); never alias, destructure or compute-index `$` or a namespace.
- Event names are string literals; don't shadow `on`.
- Only relative imports plus `claude-code`; top-level `import`, no `require` or dynamic `import()`.
- Pass `$` only to top-level functions (or `function`-declared imports, v2.1.299+), not closures or methods.

## Test and debug

1. `claude plugin validate <dir>` — prints `hooks:` and `calls:` lines. A missing hook there means it won't run. A misspelt event like `tol.call` can still pass, so check it against the types.
2. `claude --plugin-dir <dir>` loads it for one session and hot-reloads on save. The reload re-runs `register`, so module-level variables reset; keep state in `atom`/`$.store`.
3. `claude -p "/cmd" --plugin-dir <dir>` checks a command without a UI.
4. `claude plugin test` runs `*.test.ts` (`import { test, expect } from 'claude-code/testing'`). It needs no network.
5. Check `/plugin` → Installed. A transcript line prefixed with the mod name reports a failed reload. `$.ui.log(msg, { to: 'debug' })` writes to the debug log (`claude --debug`).
6. Mods Claude writes ad hoc go in `~/.claude/dev-mods/<session-id>/`. Copy them out to keep them.

## Limits and gotchas

- A hook may run for 40 s (10 s before v2.1.339). `prompt.edit` gets 50 ms, `ui.render` waits up to 30 s on API calls, and `process.run` times out after 30 s by default.
- `fs.read`/`write` handle up to 4 MiB, and `fs.write` isn't atomic, so use `$.store` for data shared between sessions. `ui.invalidate('ui.render')` is throttled to about 10/s.
- Names (commands, panes, ids) may use only `[A-Za-z0-9_-]` and be at most 64 characters.
- Mods don't load under `--bare`, `--safe-mode`, `disableAllHooks`, an untrusted workspace or a managed-settings block.
- `validate` rejects plugin names starting with `claude-`, `anthropic-` or `cc-plugin-`. This plugin's own name (`claude-code-ui`) hits that rule; it still loads.
- Desktop-only sites (`Backdrop`) and VS Code ignore some props. Check the render-site table in the mods reference.

## Unverified

- The `Next` type in detail, `ui.key`, `prompt.edit`, `tool.offer`/`tool.describe`/`prompt.section` (`breakPromptCache`), `$.tool.register`, and the `prependPlugins`/`appendPlugins` tiers. These appear in the docs but in none of the local examples.
- Whether listing several `modules` is officially supported (it works here, but the docs describe one).
