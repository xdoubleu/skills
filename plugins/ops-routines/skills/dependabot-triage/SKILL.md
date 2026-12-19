---
name: dependabot-triage
description: Go through every open Dependabot, code-scanning and secret-scanning alert, bump whatever has an available fix (grouped into a few reviewable PRs), and file a board task for whatever doesn't. Use when asked to "triage security alerts", "go through Dependabot", "check security alerts", or from monitoring-sweep. Reads .claude/repo.config.json.
---

# dependabot-triage

## Config

Read `.claude/repo.config.json` at the repo root first (schema: this plugin's README). If the file is missing, is not valid JSON, or lacks a required key, stop and say exactly `repo.config.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found`); never guess. A tool key (`board.*`, `ops.tools.*`) is a full MCP tool name or its tail (`get_alerts`, `sentry__search_issues`), matched case-insensitively against the end of a session tool's name; a configured tool missing from the session counts as not configured, so say so and stop. Required here: `repoId`, `board.listTasks`, `board.createTask`, `areas`.

Then read the repo's `AGENTS.md`, the `AGENTS.md` of each module in scope, and what they link for this work: the repo's docs, which hold its own tools, paths, thresholds and exceptions. They win on repo facts, this skill on procedure.

Every alert ends fixed, dismissed, or tracked in a task. None is silently
skipped.

**GitHub access:** use `gh` interactively. A factory job with
`WARDCASE_PROXY` set has no `gh`: read REST paths with
`curl -fsS --noproxy '*' "$WARDCASE_PROXY/cred-gh/<path>"` (GET only), file
tasks instead of PRs, and dismiss nothing.

To dismiss an alert, send `PATCH` to its alert path. If the route allows no
writes, file a task for the owner instead. Valid reasons per type:

| Type | Path | Body | Reasons |
|---|---|---|---|
| Dependabot | `repos/{o}/{r}/dependabot/alerts/{n}` | `{"state":"dismissed","dismissed_reason":…}` | `fix_started`, `inaccurate`, `no_bandwidth`, `not_used`, `tolerable_risk` |
| Code scanning | `repos/{o}/{r}/code-scanning/alerts/{n}` | `{"state":"dismissed","dismissed_reason":…}` | `false positive`, `won't fix`, `used in tests` |
| Secret scanning | `repos/{o}/{r}/secret-scanning/alerts/{n}` | `{"state":"resolved","resolution":…}` | `false_positive`, `wont_fix`, `revoked`, `used_in_tests`, `pattern_deleted` |

1. **Pull the open alerts** from `dependabot/alerts?state=open`,
   `code-scanning/alerts?state=open` and `secret-scanning/alerts?state=open`.
2. **Dependabot:** for each alert, find its manifest (the area in `areas`
   whose paths hold it), whether the dependency is direct or transitive, and
   the patched version.
   - Group fixes into a **few PRs:** one per manifest, bumped with the
     ecosystem's own tool and verified with that area's `gates`. Each PR goes
     through `start-task`/`finish-task` and lists the alert numbers it
     resolves.
   - **One overrides PR per manifest.** Override bumps (npm `overrides`, Go
     `replace`) share one map, so two in-flight override PRs conflict. Batch
     every override into one PR. Before opening another, check the board
     for an open override task on that manifest and add to it instead.
   - **No upstream fix:** don't work around it. Collect these alerts into
     one task through `refine-task` (`status: ready`, label
     `routine-found`) listing each alert's URL, package and reason, and leave
     the alerts open. Dismiss one as `tolerable_risk` only after a human has
     accepted the risk in that task.
   - **A breaking major bump that is the only fix:** flag it for a human
     decision.
3. **Code scanning:** read the flagged file and the rule's own semantics.
   Fix the actual hole through `start-task`/`finish-task` without breaking
   the legitimate mechanism the code implements, such as a cache other
   workflows depend on.
4. **Secret scanning:** never assume a false positive.
   - Search the full history: `git log -p -S <distinctive-substring>`.
   - A fixture or placeholder that matches a secret pattern: replace it with
     an obviously fake value in a normal PR. After the merge, dismiss each
     alert it resolved as `false_positive`.
   - Anything that looks real: don't dismiss it and don't treat it as safe.
     Rotation needs a human with provider access, so file a task titled as a
     live credential exposure, with the alert URL in its body
     (`status: ready`, label `routine-found`), and move on.
5. **Report** a table: alert → fixed in PR #N, dismissed (number and reason),
   tracked in task <id> awaiting a human, or open pending a PR merge.
