---
name: setup-statusline
description: Symlink this machine's status line (~/.claude/statusline.sh) to the statusline plugin's script in the marketplace clone, and verify settings.json wires it up. Use when the status line is missing, out of date, installed as a plain copy, still pointing at the old agent-hygiene script, or when setting up the statusline plugin on a new machine.
---

# Setup Status Line

Plugins can't declare `statusLine`, so `~/.claude/settings.json` points at `~/.claude/statusline.sh`,
a symlink into the marketplace clone (`~/.claude/plugins/marketplaces/xdoubleu-skills`). Linking the
clone rather than a versioned cache directory keeps the script current after every `/plugin update`.

```bash
sh "${CLAUDE_PLUGIN_ROOT}/skills/setup-statusline/scripts/setup-statusline.sh"
```

Without `${CLAUDE_PLUGIN_ROOT}`, run
`~/.claude/plugins/marketplaces/xdoubleu-skills/plugins/statusline/skills/setup-statusline/scripts/setup-statusline.sh`.

## Notes

- Idempotent; it only replaces `~/.claude/statusline.sh` when it isn't already the right symlink.
- It never edits `settings.json`: when the `statusLine` entry is missing or wrong it prints the JSON
  to add; apply it only with the user's confirmation.
- The staleness badge needs the plugin's `SessionStart` hook, so it appears from the next session on.
  Yellow `restart`: the clone is newer than what this session loaded. Red `/plugin update`: upstream
  is newer than the clone (checked at most every 10 minutes).
