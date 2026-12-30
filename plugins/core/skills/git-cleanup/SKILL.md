---
name: git-cleanup
description: Remove local git worktrees and branches for PRs already merged (including squash merges), remote branches of closed PRs, and stale worktrees whose PR is closed or gone. Use when asked to "clean up branches", "prune merged branches/worktrees", "git cleanup", or before starting fresh work when the repo has accumulated stale worktrees. Also runs automatically as a SessionStart hook in this plugin — this skill is for an on-demand run outside that (e.g. right after a merge, without waiting for the next session).
---

# Git Cleanup

Removes local worktrees and branches whose PR has already merged upstream,
remote branches of closed PRs, and stale worktrees that have no open PR and
no uncommitted work — safe to run repeatedly, and skips anything still in
active use (the current branch, the default branch, or a `locked` worktree).

This plugin already runs the same cleanup automatically at the start of
every session (see `hooks/hooks.json`), so most of the time nothing needs
to be done by hand. Use this skill when an on-demand run is wanted sooner
than the next session start — e.g. right after watching a PR's auto-merge
land.

Run the script bundled with this plugin:

```bash
sh "scripts/git-cleanup.sh"
```

## Notes

- Never removes the default branch's own checkout, the branch currently
  checked out in the session's own worktree, or a worktree marked `locked`
  in `git worktree list --porcelain`.
- A local branch only gets deleted once a merged PR from it contains its last
  commit, so squash merges count and work committed after the merge is kept.
- A worktree with uncommitted or non-ignored untracked files is kept and
  reported, and so is its branch; ignored build output such as `node_modules`
  goes with a removed worktree.
- A worktree whose branch has no open PR is removed once it is idle for
  `GIT_CLEANUP_STALE_DAYS` days (default 14); the local branch is kept so
  unmerged commits are never lost.
- A remote branch is deleted when its PR is `CLOSED` (or `MERGED` but still on
  origin) and the remote tip is still that PR's head; commits pushed after the
  PR closed are kept and reported.
- One `gh pr list --state all` call covers the whole repo, so many worktrees do
  not mean one API call per branch.
- No-ops entirely outside a git repo, so the automatic hook is safe to run
  from any working directory.
