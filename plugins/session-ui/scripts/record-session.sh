#!/bin/sh
# SessionStart and UserPromptSubmit: record which marketplace version this session
# runs. Hooks run from the loaded plugin root, so an in-place reload shows up here.
STATE_DIR="$HOME/.claude/statusline-state"
mkdir -p "$STATE_DIR"
INPUT=$(cat)
SESSION=$(echo "$INPUT" | jq -r '.session_id // empty')
[ -n "$SESSION" ] || exit 0
basename "${CLAUDE_PLUGIN_ROOT:?}" > "$STATE_DIR/$SESSION.loaded"
[ "$(echo "$INPUT" | jq -r '.hook_event_name // empty')" = "SessionStart" ] \
  && find "$STATE_DIR" -type f -mtime +7 -delete 2>/dev/null
exit 0
