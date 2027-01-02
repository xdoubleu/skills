# product-analysis

Product and board analysis (skills are `product-analysis:<skill>`). Install with
`/plugin install product-analysis@xdoubleu-skills`; it needs `config`
(`config:repo-config`). Refining tasks files through this same plugin; only the
owner moves cards to Ready.

| Skill | Needs | Does |
|---|---|---|
| `refine-task` | board keys, `labels`, `priorityRule` | Grill one task's scope, then write its spec/labels/priority; leaves the card in Backlog. |
| `refine-feature` | same + `board.createTask` | Grill the feature, then slice it into tasks that each fit one job. |
| `board-hygiene` | `board.listTasks`, `getTask`, `moveTask`, `commentTask`, `listRoutines` | Reconcile Backlog, Waiting and Ready; report stale waits and failed routines. |
| `posthog-ux-discovery` | `ops.tools.analytics` | Mine PostHog for friction signals and file evidence-backed tasks. |
| `mobile-review` | `ops.web.dir`, `ops.web.viewport` | Measure and read changed web code at phone size. |
| `grilling` | none | Vendored Matt Pocock interview (MIT; licence and source commit in `skills/grilling/`), used by `refine-*`. |

## Config

```json
"board": { "listRoutines": "factory_list_routines" },
"ops": {
  "tools": { "analytics": "posthog__exec" },
  "analyticsQueries": [{ "name": "slow loading", "file": "web/lib/uxTiming.sql" }],
  "web": {
    "dir": "web",
    "viewport": { "width": 375, "height": 667 },
    "auditCommand": "npm --prefix web run mobile:audit:local --"
  }
}
```

| Key | Used by | Meaning |
|---|---|---|
| `board.listRoutines` | `board-hygiene` | Board routine-list tool. |
| `ops.tools.analytics` | `posthog-ux-discovery` | Analytics MCP tool (full name or tail, matched case-insensitively). |
| `ops.analyticsQueries[]` | `posthog-ux-discovery`, optional | `{name, file}`: a repo HogQL file (path from the repo root) over the repo's own events, run beside the bundled templates. |
| `ops.web.dir`, `viewport` | `mobile-review` | The web app and the `{width, height}` to review at. |
| `ops.web.auditCommand` | `mobile-review`, optional | Measures routes passed after it. |

All skills need `repoId` and the `board.*` tools they call (see the `config`
plugin README), loaded through `config:repo-config`. Tool keys and repo facts
(app layout, routes, targets in the repo's `AGENTS.md` files and docs) follow
`config:repo-config`.

OpenCode gets the skills through `npx skills add xdoubleu/skills -a opencode --skill <name> …`.
