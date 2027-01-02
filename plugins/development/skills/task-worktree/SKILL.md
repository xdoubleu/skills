---
name: task-worktree
description: Set up a fresh git worktree off up-to-date main/master before starting a new coding task. Use when beginning a new feature, bug fix, or any change in a git+GitHub repo that doesn't yet have a dedicated worktree — pair with the ship-pr skill when the work wraps up.
---

# Task Worktree

The opening move of any task: get a clean, current, isolated place to work
*before* the first edit. Never edit in the main checkout or reuse an
existing branch/worktree — even one from earlier in this same session; it
may already be merged or based on a stale default branch.

## 1. Pull latest default branch

Find the repo's default branch (`git symbolic-ref refs/remotes/origin/HEAD`,
falling back to `main` or `master`), then `git fetch origin <default>` — or
`git checkout <default> && git pull` from the repo root. Don't explore or
plan against a stale checkout: another session or teammate may have merged
changes since you last looked.

## 2. Create a completely fresh worktree

Worktrees live in one place per repo, never as siblings of the checkout and
never under the repo's own `.claude/worktrees/`. Resolve the path, then
create it, with one command:

```bash
wt=$(scripts/new-worktree.sh <descriptive-branch-name> [<default>] [<base-ref>])
```

It fetches the default branch, resolves the path (`scripts/worktree-path.sh`),
runs `git worktree add` off `origin/<default>` (or off `<base-ref>` when given)
and prints the path. For a stacked branch whose lower branch is not pushed yet,
pass that local branch as `<base-ref>`: `new-worktree.sh <branch> main
<lower-branch>`. Always use it: never run `git worktree add` yourself or pick a
path (a sibling folder next to the checkout, `.claude/worktrees/`), even when it
looks like a one-liner.

The root is `worktreeRoot` from `.agents/repo.json` if set, else
`<parent of the main checkout>/_worktrees/<repo>`. Use only plain `git`
for this: no agent-specific worktree tool (Claude Code's `EnterWorktree`
and the like), so the flow is the same in Claude Code and OpenCode. Work in
`$wt` by its absolute path from here on.

Never `git checkout -b <branch>` in place in a directory this session did
not create itself with `git worktree add` — a shared or orchestrator-managed
worktree can have its branch switched back out from under you by a
concurrent process at any point (observed in practice: a `git checkout -b`
there was silently reverted mid-session, costing several tool calls to
notice and recover).

**After switching, every subsequent file-editing tool call's absolute path
must be rebased onto the new worktree directory** — don't keep reusing an
absolute path prefix from earlier in the session (the original checkout, or
a prior worktree). Nothing rewrites old paths automatically: a stale prefix
silently edits the wrong checkout, and a shell `cd` doesn't persist between
tool calls either, so `pwd` alone won't catch it. If this happens, recover
by diffing the wrongly-edited files (`git diff --cached`/`git diff`),
restoring that checkout to clean, and applying the diff (`git apply`) in the
correct worktree — don't just re-run the edits from memory, since that risks
drift from what was actually tested.

## Notes

- If this repo tracks work in GitHub Issues (or an equivalent tracker) and
  has its own convention for creating/labeling one, follow that convention
  before the first edit — this skill only covers the worktree/branch
  mechanics, not issue tracking.
- Once the work is done, hand off to `ship-pr` for the rebase/push/PR/
  auto-merge-policy/CI-watch flow.
- This skill never needs `gh` — branch creation and the local worktree are
  both plain `git`. `gh`'s absence (e.g. Claude Code on the web) only
  starts to matter once `ship-pr` needs to reach the GitHub
  API; see its own "when `gh` isn't available" section.
