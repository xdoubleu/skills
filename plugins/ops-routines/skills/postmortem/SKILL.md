---
name: postmortem
description: Take one production incident (an error-tracker issue, a failing job, a user-reported symptom) and go deep — establish the root cause, then answer "which tool or alert should have caught this and didn't" and file that detection gap first. Use when asked "what went wrong with X", "postmortem this", "why did X break", "root cause this", or "how did we not catch this". Reads .claude/repo.config.json.
---

# postmortem

## Config

Read `.claude/repo.config.json` at the repo root first (schema: this plugin's README). If the file is missing, is not valid JSON, or lacks a required key, stop and say exactly `repo.config.json: missing key "<dotted.path>"` (or `invalid JSON` / `not found`); never guess. A tool key (`board.*`, `ops.tools.*`) is a full MCP tool name or its tail (`get_alerts`, `sentry__search_issues`), matched case-insensitively against the end of a session tool's name; a configured tool missing from the session counts as not configured, so say so and stop. Required here: `repoId`, `board.listTasks`, `board.createTask`.

Then read the repo's `AGENTS.md`, the `AGENTS.md` of each module in scope, and what they link for this work: the repo's docs, which hold its own tools, paths, thresholds and exceptions. They win on repo facts, this skill on procedure.

Root cause plus detection for one incident. This skill reads and files tasks;
it writes no code. Fixes go through `start-task`/`finish-task`.

1. **Take the incident** (an error issue, a failed job, a symptom). If you
   only have a symptom and it isn't obvious which app it hit, ask. Don't read
   the wrong app's logs.
2. **Gather evidence** with each configured `ops.tools.*` tool (`errors`,
   `alerts`, `metrics`, `logs`), skipping any that isn't configured and
   naming it. Add the docs' extra tools, plus `git log` and the deploys in
   the window. Use `gh run view --log-failed` for a CI failure. Delegate
   noisy pulls (logs, error searches) to a subagent that returns distilled
   findings.
3. **Name the root cause** as `file:line`, not a paraphrase of the error.
4. **Assess detection.** Pick exactly one:
   - **No gap:** a tool or alert showed it, and someone acted on it.
   - **Alerting gap:** the data was visible, but nothing surfaced it.
   - **Latency gap:** it surfaced too late to act before impact.
   - **Coverage gap:** it was invisible, or a tool returned wrong or
     incomplete data.

   Don't invent a gap. A "no gap" verdict is rare, so state it explicitly.
5. **File the detection-gap task first,** through `refine-task`. Keep it
   separate from the fix task so that it survives the fix shipping. Skip this
   step on "no gap".
6. **File the root-cause fix task** through `refine-task`. A live incident is
   almost always p0 under `priorityRule`. If a task already tracks the
   incident, comment the detection verdict there instead of filing a new
   one.
7. **Record the gap** wherever the repo's docs keep the list of detection gaps, in
   that list's format.
8. **Report** the root cause (`file:line`), the detection verdict and the
   task ids.
