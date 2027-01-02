---
name: ship-pr
description: Rebase a finished branch on the latest default branch, push, open the GitHub PR, respect the repo's auto-merge policy, and watch CI to green. Use when a task's code changes are complete and ready to ship, or when asked to "open a PR", "ship this", "finish up".
---

# Ship PR

The closing move of any task, paired with `task-worktree`. Run these steps
in order — don't skip ahead to opening the PR before `dod` passes, and don't stop at "CI is running" as if that
were done.

## 0. Definition of done

Invoke `dod` before the first push and before every later push, including a
one-line fix to a red PR. A `PreToolUse` hook blocks `git push` and
`gh pr create` until the current `HEAD` carries a `dod` stamp, so run it again
after the rebase in step 1 replays upstream commits. In a `dod.pushGate: ci`
repo this is just the matching area gates, except `dod-plan.sh` promotes
`dod.commands` to local whenever a changed file matches `dod.fullLocalPaths`
(CI/workflow/build/tooling/infra config), except files matching
`dod.fullLocalSkipPaths` (hosted-runtime-only workflow/CD orchestration whose
behavior local full CI cannot exercise). Hosted CI is otherwise the full gate.

## Commit messages

Use Conventional Commits everywhere: `<type>[(<scope>)][!]: <summary>`.
`type` is one of `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`,
`build`, `ci`, `chore` or `revert`; `scope` is optional (module, app or area,
e.g. `api`, `web`, `infra`); the summary is imperative, lowercase and has no
trailing period. Mark a breaking change with `!` before the colon and explain
it in a `BREAKING CHANGE:` footer. One logical change per commit. Use the same
form for PR titles, including `gh pr create --fill`.

## 1. Rebase on the latest default branch, then open the PR yourself

Before opening the PR — not on every later push, see the note below — bring
the branch up to date:

```bash
git fetch origin <default>
git rebase origin/<default>
```

If the rebase reports conflicts, resolve them the normal way (fix the
files, `git add`, `git rebase --continue`) — never `git rebase --abort` and
skip this step. If the rebase actually replayed any upstream commits (check
`git log --oneline origin/<default>..HEAD` before and after — a no-op
rebase changes nothing there), re-run the configured `dod` check before
pushing. With `dod.pushGate: ci` that is the targeted local area gates, not
the full local matrix, unless `dod-plan.sh` sets `fullLocal: true` (a changed
file matches `dod.fullLocalPaths` and not `dod.fullLocalSkipPaths`). For
hosted-runtime-only CI/CD changes, run the targeted area/workflow/script
checks, push, and test against the hosted workflow/production instead of
waiting on unrelated local app tests. Offline work or reproducing a hosted
failure still warrants running the full local `dod.commands`.

Then push and open the PR:

```bash
git push -u origin HEAD --force-with-lease
gh pr view --json number >/dev/null 2>&1 || gh pr create --fill --base <default>
```

`--force-with-lease` (not `-f`) is safe here — this is this task's own
feature branch, not the default branch, and it refuses to overwrite anything
if someone else pushed to the same branch since your last fetch. On a
brand-new branch (nothing pushed yet) it behaves like a normal push.

Only rebase+force-push right before the PR is first created. Once a PR is
open and under review (step 3's fix-and-repush loop), just push normally —
rebasing an already-reviewed branch rewrites commits a reviewer may have
already looked at.

Never push to the default branch directly; never open as `--draft`. If a
tracking issue exists for this work, reference it in the PR body using a
closing keyword (`Fixes #123`, `Closes #123`) so it auto-closes on merge —
a bare `#123` or "Related to #123" leaves it open even after merge.

## Dependent changes: a GitHub stack

When a branch builds on another unmerged branch, don't open loose PRs with a
branch base and a "stacked on #N" note: make it a real GitHub stack with the
`gh stack` extension (`gh extension install github/gh-stack`).

- The stack is one straight line, bottom first. A change everything depends on
  (a lint rule) goes at the bottom.
- Run `dod` on every branch at its current `HEAD` before pushing any of them.
  `gh stack` pushes are not `git push`, so the hook does not stop them.
- Link existing branches or PRs, creating the missing PRs:
  `gh stack link <bottom> <next> <top>`. Add to an existing stack by passing its
  stack number first.
- After a change lower down or a merge, restack with `gh stack rebase`, rerun
  `dod`, then `gh stack push`.
- Say in the report that the stack merges from the stack view (or
  `gh stack merge`), which lands the chosen PR and everything below it on the
  default branch. Merging an upper PR on its own puts it in its parent branch.

If the extension or the repository feature is unavailable, say so and fall back
to branch bases.

## 2. Respect the repo's auto-merge policy

Read `autoMerge` from `.agents/repo.json` when the file exists. **By default
(absent or `"never"`) nothing auto-merges:** never arm auto-merge and never
merge — open a non-draft PR, wait for `mergeable` in step 3, and hand it to the
owner for review. Do not override a dependency bot's own auto-merge setting
(such as Renovate's); leave it as the repo configured it.

Only when the repo explicitly sets `"autoMerge": "allow"` may the repo's own
criteria (size thresholds, tooling/architectural file patterns, etc.) decide.
Absent such criteria, the generic default is:

- **Small, self-contained changes with no architectural/tooling footprint**:
  enable auto-merge right away, in the same breath as creating the PR —
  `gh pr merge --auto --squash` only merges once checks pass:
  ```bash
  gh pr create --fill --base <default> && gh pr merge --auto --squash
  ```
- **Anything larger, or touching shared config/tooling/CI**: do **not**
  enable auto-merge. Open a normal (non-draft) PR and wait for the user's
  own review.

## 3. Monitor CI until green, fixing it yourself if it isn't

Run the wait script `scripts/pr_wait.sh` (in this skill's folder; or the repo's
`prWaitCommand` when the repo config sets one) in the **foreground** and wait
for its exit status before reporting anything. Never run it in the background
or stop at "CI is running": a turn that ends while checks are pending or red
leaves the PR failing unobserved.

```bash
pr=$(gh pr view --json number --jq .number)
mode=mergeable   # default: no auto-merge; wait for green + conflict-free, then hand off
# mode=merged    # step 2 armed auto-merge; wait for the merge to land
bash "scripts/pr_wait.sh" "$pr" "$mode"
```

The script watches `gh pr checks --watch --fail-fast` (10s poll) until a check
result, tolerating the brief "no checks reported" gap right after push, then
polls `gh pr view` every 20s for the PR state and mergeability. Exit status:
`0` green and mergeable (or merged in `merged` mode), `1` a check failed, `2`
closed unmerged or conflicting. The polling is unavoidable: GitHub delivers
state changes by webhook, a local CLI has no endpoint for that, and
mergeability is computed lazily (`UNKNOWN` after a push). `gh pr checks` has no
`--required` alternative on ruleset-protected repos (`--required` reads classic
branch protection only), so a plain `--fail-fast` wait is what exits on real
failures.

When a check fails while the workflow run is still finishing, `gh run view
--log-failed` returns nothing yet. The job id is in the `gh pr checks` output;
read that completed failed job's log with `gh api --allow-escape-sequences
repos/<owner>/<repo>/actions/jobs/<job-id>/logs` and strip ANSI escapes (for
example `sed $'s/\x1b\[[0-9;]*m//g'`).

Exit 1 or 2 is not "done" — diagnose the actual failure from the failed job
log (don't just re-run blindly), make the targeted fix, run the configured
`dod` area gates, and push again, then run the wait script again. In a
`dod.pushGate: ci` repo let hosted CI re-run the full matrix rather than running
the full local `dod.commands` on every iteration, unless `dod-plan.sh` sets
`fullLocal: true` because the fix matches `dod.fullLocalPaths` and not
`dod.fullLocalSkipPaths`. CD/workflow orchestration fixes belong on that hosted
loop: targeted local checks, then push and verify the GitHub Actions run and
production behavior. Once the script exits 0, report the PR URL. If step 2
armed auto-merge, report that it will merge on green; otherwise, stop here and
wait for review.

The development plugin's `Stop` hook (`scripts/pr-stop-guard.sh`) blocks ending a turn
while the branch's open PR has pending or failing checks or a merge conflict,
and points you back here; it is off under `FACTORY_JOB` and after one block per
turn, so still run the wait script rather than relying on it.

## 4. Before calling it ready

- Read the PR's checks, every review comment and thread, and all code-scanning and secret-scanning findings before saying it is ready; answer or fix each. Green checks alone are not ready.
- If a decision, comment or discovery changed what the PR says or does after it was opened, reread the whole body and diff against it; an earlier "ready" is stale.
- For user-visible UI changes, put before/after screenshots in the PR body at the same viewport, theme and device, so the change can be compared.
- When the body gives the owner steps, read the code behind them and try the exact order start to end where you can. Say what you ran and what you only expect; do not promise something still unproven.

## When `gh` isn't available (e.g. Claude Code on the web)

Check `command -v gh >/dev/null 2>&1` before step 1 rather than assuming —
some environments (notably Claude Code on the web) have no `gh` binary but
do have `mcp__github__*` tools mounted. Every step above still applies
conceptually; only the mechanics change:

- **Rebase and push (step 1's git parts)** are unaffected — plain `git
  fetch`/`rebase`/`push` never needed `gh`. Only the PR-creation line
  changes: replace `gh pr create --fill --base <default>` with whatever
  pull-request-create tool the mounted GitHub MCP server exposes. Exact tool
  names have churned across server releases (recent ones consolidated many
  single-purpose PR tools into fewer general ones, e.g. a `pull_request_write`-
  style tool with a `method`/`action` parameter) — don't hardcode a name
  here; discover what's actually mounted this run (list or search the
  available tools for "pull request"). Pass the same fields `--fill` would have inferred: title, body
  (including the closing keyword for the tracking issue — `Fixes #123`),
  base branch, head branch, and explicitly a non-draft flag.
- **Auto-merge (step 2)** — with the default (absent or `"never"`) there is
  nothing to arm; leave the PR open and non-draft for review. Only when the
  repo explicitly allows it, look for an auto-merge-eligible parameter on the
  same PR write/merge tool. If the mounted server's tool set has no way to
  arm auto-merge distinct from an immediate merge (this has genuinely
  varied across server versions), do not fake it by merging early or by
  silently leaving auto-merge unset — leave the PR open and non-draft, and
  say explicitly in your report that auto-merge could not be armed and
  needs a `gh pr merge --auto` from a session that has `gh`. Never relax the
  auto-merge *decision* itself (step 2) because the mechanics changed — the
  decision is unaffected by which path enacts it.
- **Watching CI (step 3)** — replace `scripts/pr_wait.sh`'s `gh pr checks
  --watch` and `gh pr view` with the equivalent PR-status/checks-read tool
  (again, discover the actual name rather than assuming one). There's no MCP
  subscribe/watch primitive either, so poll it the same way: no faster than
  20s, exit on a terminal state, tolerate one flaky call rather than aborting
  the loop.

Whichever path is used, the result must be identical: same PR body (closing
keyword and all), non-draft either way, same auto-merge decision made per
step 2.

## Notes

- Never skip hooks (`--no-verify`) or bypass signing (`--no-gpg-sign`)
  unless the user has explicitly asked for it. If a hook fails, investigate
  and fix the underlying issue.
- Prefer whatever this repo's own lint/test/build commands are (Makefile
  targets, npm scripts, etc.) over ad-hoc equivalents for every check in
  this skill.
- After a change deploys, verify the live state itself where the repo exposes
  it (active alerts, each probe's outcome, logs, addresses), not only that
  the deploy job or a status code was green.
