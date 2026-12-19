#!/bin/sh
# SessionStart: record which marketplace version this session loaded.
STATE_DIR="$HOME/.claude/statusline-state"
mkdir -p "$STATE_DIR"
SESSION=$(jq -r '.session_id // empty')
[ -n "$SESSION" ] || exit 0
basename "${CLAUDE_PLUGIN_ROOT:?}" > "$STATE_DIR/$SESSION.loaded"
find "$STATE_DIR" -type f -mtime +7 -delete 2>/dev/null
exit 0
