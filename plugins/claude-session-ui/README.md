# claude-session-ui

Claude Code-only UI. Not portable: an OpenCode version would be its own plugin.

- **outbox** (`hooks/outbox.tsx`): a pane listing what this session delivered — worktrees (clean/dirty, commits ahead), PRs (open/merged/closed, CI state), artifacts, board tasks, `.md` files written. `/outbox` opens it; it also opens on the first delivery and refreshes every minute. Needs `gh` signed in.
- **plan sidebar** (`hooks/plan-sidebar.tsx`): opens a pane with `plan-for-review.md` whenever it is written or edited (the `plan` skill writes it); `/plan-sidebar` reopens it. Read-only: comment in chat.
- **follow-ups sidebar** (`hooks/followups-sidebar.tsx`): the same for `FOLLOWUPS.md` (written by `implement-work`) in a second pane; `/followups-sidebar` reopens it.
- **status line** (`skills/setup-statusline`, `scripts/record-session.sh`): run `setup-statusline` once to link `~/.claude/statusline.sh`.

Mods only record what happens after they load.
