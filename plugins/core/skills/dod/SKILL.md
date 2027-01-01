---
name: dod
description: Run the repo's definition of done before any push or PR — the configured local gates (local gate) or fast pre-flight (CI-first), plus full local commands for configured CI/tooling paths — then record the pass for this commit. Use before pushing, opening or updating a PR, fixing a red PR, or when asked "is this done", "run the gates", "run CI locally".
---

# Definition of done

The one definition of "ready to push". `ship-pr`, `finish-task` and `red-pr-repair` call it; call it yourself before any `git push` or `gh pr create`, including a one-line fix to a red PR.

## Config

Load config with `repo-config`. The gates are `dod.commands` (repo-wide, e.g. the repo's full local CI) and, when the repo splits them by path, `areas[]`. A repo with neither has no definition of done: say so and stop. Never guess a gate.

Evaluate the plan with `sh "scripts/dod-plan.sh"` (the script lives in this skill's folder) from the repo root — `cd` to `_root` first if `repo-config` resolved a multi-repo workspace child. It reads `.agents/repo.json` and the changed files and prints JSON: `localCommands` (run these), `delegatedCommands` (left to CI), `fullLocal`, `fullLocalMatches`, `fullLocalSkipMatches`, `areas`, `ciOnly` and `ciCheck`. Follow the plan; never decide the scope yourself. Rerun it whenever the config or diff changes.

Optional keys under `dod`:
- `pushGate`: `local` (default) or `ci`.
  - `local`: before pushing, run every matching area gate and every command in `dod.commands` locally.
  - `ci` (CI-first): before pushing, run every matching area gate plus `dod.preflight` only; `dod.commands` and `dod.ciOnly` are the full hosted gate and run in parallel on CI. Do not run the full local command set on every push.
- `fullLocalPaths`: array of shell-case globs (same as `areas[].paths`; `*` crosses `/`, e.g. `.github/**`, `Makefile`) for CI, workflow, build, tooling and infra config. Under `pushGate: ci`, if any changed file matches, `dod-plan.sh` sets `fullLocal: true` and puts every `dod.commands` entry in `localCommands` instead of `delegatedCommands`: those changes must pass the full local gate before pushing. Matching files are listed in `fullLocalMatches`.
- `fullLocalSkipPaths`: optional shell-case globs that stay delegated to hosted CI even when they match `fullLocalPaths` (reported in `fullLocalSkipMatches`). Use for paths whose full local gate cannot exercise the change — typically GitHub Actions workflow/CD orchestration whose artifact, token-permission, job-DAG and production-deploy behavior only runs on hosted CI. Still run the configured area gates and `preflight` (including targeted workflow/script tests), then push and verify the hosted run; do not use this to skip local checks for code, build, tooling or infra changes a local gate actually covers.
- `preflight`: extra local commands for `pushGate: ci` (e.g. fast lint/script checks). May be absent or empty.
- `ciOnly`: hosted checks no local command covers; list them as `not run (delegated to CI)` in `ci` mode.
- `ciCheck`: optional name of the required hosted aggregate check (e.g. `ci-pass`) to name in the report.

## 1. Run

1. Run `sh "scripts/dod-plan.sh"` and keep its JSON output. It lists changed files (`git diff` vs `origin/<default>`, else `<default>`, plus uncommitted), every matching `areas[]` gate, the selected pre-flight and the full-local decision from `dod.fullLocalPaths` (minus `dod.fullLocalSkipPaths`).
2. Run every entry in `localCommands` in order: area gates first, then `preflight`, then `dod.commands` when `fullLocal` is true. `sh "scripts/dod-run.sh"` does exactly that for you and records the pass for this worktree; run the commands yourself instead if you prefer, but `dod-mark.sh` will enforce and rerun anything unrecorded. A gate listed by the plan always runs, even for a docs-only diff. Do not drop a `dod.commands` entry when `fullLocal` is true because the change "looks small".
3. Run to the end; collect every failure before fixing, so one pass finds them all.
4. Fix failures and rerun the failed gates (and rerun `dod-plan.sh` if the fix changed files). Never skip, weaken or quarantine a local gate, and never bypass hooks.
5. Before starting a long local gate, check whether another one is already running for the same repo (for example `pgrep -fl <gate-command>`). A wrapper's lock does not cover the bare gate: two full checks at once compete for build tools, ports and test databases, and can fail each other. Wait for or stop the other one first.
6. Run long gates in the background without a short command timeout. A timed-out gate is not a result; let it finish, or use a parallel full-check wrapper only when no other full check is running.

Also run `dod.commands` locally when working offline or reproducing a red hosted check, even if the plan delegated them to CI. Those are extra local runs on top of the configured plan.

A gate that cannot run here (needs docker, nix, macOS, secrets) is `not run: <reason>`. In `ci` mode, list each `delegatedCommands` entry as `not run (delegated to CI)` and each `dod.ciOnly` entry the same way — optionally naming `dod.ciCheck`. When `fullLocal` is true because of `fullLocalPaths`, say so and name the matched files; those full commands are local results, not delegated. When `fullLocalSkipPaths` kept files delegated, name them and say hosted CI is their test; still run their targeted preflight/script checks. Say it plainly in the report; a local pass does not stand in for hosted checks. If a gate is skipped only because a tool is missing from PATH, try the project's dev shell or tool directory before reporting it as not run.

## 2. Design review

When the change touches code, a reviewer checks it as `code-design` describes under
Reviewing. One review covers the change: run it again only when later commits alter the
design (a new type, interface, dependency or decision), not for a small fix. Fix `REWORK`
findings and rerun the gates; name the debt you leave in the report. Under `FACTORY_JOB`
skip it and leave it out of the report.

## 3. Record

Only when every runnable gate in the plan passed (including the full `dod.commands` when `fullLocal` is true), the design review is not `REWORK` and the worktree has no uncommitted tracked changes:

```bash
sh "scripts/dod-mark.sh"
```

`dod-mark.sh` reads `.agents/repo.json` through `dod-run.sh` and is the enforcement point: it verifies a recorded pass for this worktree, or runs every `localCommands` entry (preflight, matching area gates and full `dod.commands` when `fullLocal`) itself. It refuses to stamp if any command fails or a preflight/full-local check is missing, and writes the results and `HEAD` into `.git/dod-pass`. The core plugin's `PreToolUse` hook blocks `git push` and `gh pr create` unless that stamp has `HEAD` and only passing commands, so any new commit, including a rebase, needs a fresh run. In `ci` mode the stamp records that the local plan passed; when `fullLocal` is false, hosted required checks (`dod.ciCheck`/the PR checks) still gate merge. Run the stamp script in its own shell command and the push or PR creation in a later command: a combined `dod-mark && git push` is blocked before the stamp is written.

## 4. Check claims

Before reporting work as done or a gate as passed:

- Read each command's own result and output, not only that it ran: a check that did not run, failed, or tested something else is not a pass. Say what was proven and what was only probable.
- Check the actual config, and read the source of the version in use, before saying something is missing, limited or cannot be done; docs not mentioning it is not evidence it is not there. Read the repo, docs, decision log and existing services or CI output before asking a question or proposing a new build. After a config or infrastructure change, read the first run's full list of changes before trusting it.
- When a change touches a setting or a page with instructions, try it end to end in the target environment as the user will, on the setting itself — not only in tests.
- Reread the task's or plan's own lines for this step before calling it done.
- Never print a container's or process's full environment and filter the output afterwards; read the one variable you need by name.

## 5. Report

One line per `localCommands` entry using its label: `<area>/<gate>`, `preflight` or `dod.commands`. Then `design=<verdict>|not run (<reason>)`, the `delegatedCommands`/`ciOnly` delegation lines when `pushGate` is `ci`, and `fullLocal=<reason> (<matched files>)` when a `fullLocalPaths` match promoted the full gate, or `fullLocal=delegated (<skipped files>)` when `fullLocalSkipPaths` kept them on CI. Add how long the slowest gate took and which gates failed before they passed. Under `FACTORY_JOB` this feeds the `Checks:` line `finish-task` writes.

## 6. Retro

Once the push's PR checks have finished, invoke `session-retro` with those times and
failures, whether or not a task or `finish-task` is involved. Run it once per piece of work,
not per push; for a stack of PRs, once at the end. Skip it under `FACTORY_JOB`.
