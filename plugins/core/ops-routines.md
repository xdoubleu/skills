# Ops routines

The ops routine skills of the `core` plugin, for a repo whose tasks live on the
factory board. Invoke them manually: the factory is paused, so they are not
currently scheduled. `prod-pentest`, `red-pr-repair`, `factory-retro` and
`posthog-ux-discovery` are deferred as scheduled routines until the factory
returns; `board-hygiene`'s scheduled routine was dropped and the skill stays
for manual board tidying. The `FACTORY_JOB` mode in these skills applies when
the factory runs.

No skill names a repo, app, path or tool: it all comes from `.agents/repo.json`
(the file the task-lifecycle skills read; these skills add the `ops` block and
`board.listRoutines`) and from the repo's own `AGENTS.md` files and docs.

| Skill | Needs | Does |
|---|---|---|
| `sentry-triage` | `ops.tools.errors` | Root-cause and file each untracked unresolved error. |
| `postmortem` | board keys | One incident: root cause plus the detection gap, filed first. |
| `monitoring-sweep` | `ops.tools.alerts` | Sweep every signal, cluster, dispatch a subagent per workstream. |
| `dependabot-triage` | none | Fix, dismiss or track every security alert. |
| `red-pr-repair` | `ops.redPr.agentBranchPrefix` | Drive red and stuck PRs to green and mergeable; red default branch first. |
| `mobile-review` | `ops.web.dir`, `ops.web.viewport` | Measure and read changed web code at phone size. |
| `posthog-ux-discovery` | `ops.tools.analytics` | Mine PostHog for friction, file evidence-backed tasks. |
| `factory-retro` | `ops.tools.jobStats` | Cluster job retros and timings, file the gaps. |
| `board-hygiene` | `board.listRoutines` | Reconcile Backlog, Waiting and Ready. |
| `prod-pentest` | `ops.pentest.target` | Non-destructive production security checks, one task per finding. |

All of them also need `repoId` and the `board.*` tools they call (see the
`core` README), load them through `core:repo-config`, and file tasks through
`refine-task` in **Backlog** — only the owner moves cards to Ready. A skill
whose keys or tools are missing stops.
OpenCode: `npx skills add xdoubleu/skills -a opencode --skill <name> …`.

## Config

```json
"board": { "listRoutines": "factory_list_routines" },
"ops": {
  "tools": {
    "errors": "sentry__search_issues",
    "alerts": "get_alerts",
    "metrics": "prom_query",
    "logs": "get_logs",
    "jobStats": "factory_job_stats",
    "analytics": "posthog__exec"
  },
  "analyticsQueries": [{ "name": "slow loading", "file": "web/lib/uxTiming.sql" }],
  "sweepQueries": [{ "name": "api 5xx rate", "query": "sum(rate(http_5xx[5m]))", "threshold": 1 }],
  "gather": { "mcp": [
    { "route": "/mcp", "calls": [{ "key": "alerts", "tool": "get_alerts" }] },
    { "route": "/mcp-sentry", "calls": [{ "key": "errors", "tool": "search_issues",
      "args": { "naturalLanguageQuery": "is:unresolved", "limit": 25 } }] }
  ] },
  "redPr": { "agentBranchPrefix": "agent/", "commentAuthor": "my-routines-bot" },
  "web": { "dir": "web", "viewport": { "width": 375, "height": 667 }, "auditCommand": "npm --prefix web run mobile:audit:local --" },
  "pentest": { "target": "https://example.com" }
}
```

| Key | Used by | Meaning |
|---|---|---|
| `ops.tools.*` | see table | An MCP tool: the full name or its tail, matched case-insensitively against the end of a session tool's name, so `get_alerts` matches `mcp__board__get_alerts`. Absent from the session counts as not configured. |
| `ops.sweepQueries[]` | `monitoring-sweep`, optional | `{name, query, threshold}` run through `ops.tools.metrics`. |
| `ops.gather.mcp[]` | `monitoring-sweep`, optional | `{route, calls: [{key, tool, args?, path?}]}`: what `gather.mjs` calls on each factory proxy route; `path` picks a field of the result before it is shortened. |
| `ops.redPr.agentBranchPrefix` | `red-pr-repair` | Branch prefix of factory job PRs. `commentAuthor` (optional) marks the routine's own comments. |
| `ops.web.dir`, `viewport` | `mobile-review` | The web app and the `{width, height}` to review at. `auditCommand` (optional) measures routes passed after it. |
| `ops.analyticsQueries[]` | `posthog-ux-discovery`, optional | `{name, file}`: a repo HogQL file (path from the repo root) over the repo's own events, run beside the bundled templates. |
| `ops.pentest.target` | `prod-pentest` | The only origin it may probe. |

## Repo facts

The skills say what to do; the repo says where things are: its config keys
above, and its `AGENTS.md` files and the docs they link. No skill-specific
files live in the repo.

## Factory jobs (when the factory runs)

In a factory job (`FACTORY_JOB`), GitHub is read through the wardcase
credential route, `curl -fsS --noproxy '*' "$WARDCASE_PROXY/cred-gh/<path>"`,
GET only. The routines file tasks there, and never push or open PRs. The
legacy factory and runner are paused/removed, so this mode is not active
today.
