# outbox

A Claude Code mod: a pane beside the chat listing what this session delivered.

- Worktrees (`git worktree add`, EnterWorktree): clean/dirty, commits ahead.
- PRs (`gh pr create`): open/merged/closed, CI green/red/running.
- Artifacts published, factory board tasks created, `.md` files written.

Run `/outbox` to open it; it also opens on the first delivery. Status refreshes every minute. Needs `gh` signed in for PR status. Only records what happens after it loads.
