#!/bin/bash
input=$(cat)
STATE_DIR="$HOME/.claude/statusline-state"
MARKET_DIR="${STATUSLINE_MARKETPLACE_DIR:-$HOME/.claude/plugins/marketplaces/xdoubleu-skills}"
mkdir -p "$STATE_DIR"

j() { echo "$input" | jq -r "$1 // empty"; }
SESSION=$(j '.session_id')
CWD=$(j '.workspace.current_dir'); [ -n "$CWD" ] || CWD=$(j '.cwd')

# Repo and worktrees: every worktree this session has been in, current one starred.
REPO=""; WT_SEG=""
if [ -n "$CWD" ] && TOP=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null); then
  COMMON=$(cd "$CWD" && cd "$(git rev-parse --git-common-dir)" && pwd)
  MAIN_TOP=$(dirname "$COMMON")
  REPO=$(basename "$MAIN_TOP")
  if [ -n "$SESSION" ]; then
    WT_FILE="$STATE_DIR/$SESSION.worktrees"
    grep -qxF "$TOP" "$WT_FILE" 2>/dev/null || echo "$TOP" >> "$WT_FILE"
    LIST=""
    while IFS= read -r wt; do
      [ -d "$wt" ] || continue
      [ "$wt" = "$MAIN_TOP" ] && name="main" || name=$(basename "$wt")
      [ "$wt" = "$TOP" ] && name="*$name"
      LIST="${LIST:+$LIST, }$name"
    done < "$WT_FILE"
    [ "$LIST" != "*main" ] && WT_SEG="[$LIST]"
  fi
fi

# Marketplace staleness: loaded (this session) vs installed (local clone) vs upstream.
STALE=""
LOADED=$(cat "$STATE_DIR/$SESSION.loaded" 2>/dev/null)
if [ -n "$LOADED" ] && [ -d "$MARKET_DIR/.git" ]; then
  LOCAL=$(git -C "$MARKET_DIR" rev-parse HEAD 2>/dev/null)
  # A marketplace update reloads plugins in place without a new SessionStart, so
  # adopt the installed version for this project once it matches the local clone.
  INSTALLED=$(jq -r --arg top "${TOP:-}" '
    .plugins["statusline@xdoubleu-skills"] // []
    | map(select(.scope == "user" or .projectPath == $top))
    | (map(select(.scope == "project")) + map(select(.scope == "user")))[0].version // empty
  ' "$HOME/.claude/plugins/installed_plugins.json" 2>/dev/null)
  if [ -n "$INSTALLED" ] && [ -n "$LOCAL" ] && [ "${LOCAL#"$INSTALLED"}" != "$LOCAL" ] \
      && [ "$INSTALLED" != "$LOADED" ]; then
    LOADED=$INSTALLED
    echo "$LOADED" > "$STATE_DIR/$SESSION.loaded"
  fi
  REMOTE_FILE="$STATE_DIR/upstream-head"
  if [ -z "$(find "$REMOTE_FILE" -mmin -10 2>/dev/null)" ]; then
    touch "$REMOTE_FILE"
    ( git -C "$MARKET_DIR" ls-remote origin HEAD 2>/dev/null | head -1 | cut -f1 > "$REMOTE_FILE.tmp" \
        && [ -s "$REMOTE_FILE.tmp" ] && mv "$REMOTE_FILE.tmp" "$REMOTE_FILE" ) >/dev/null 2>&1 &
  fi
  REMOTE=$(cat "$REMOTE_FILE" 2>/dev/null)
  if [ -n "$REMOTE" ] && [ "${REMOTE#"$LOADED"}" = "$REMOTE" ] && [ "$REMOTE" != "$LOCAL" ]; then
    STALE=$(printf '\033[31m⚠ skills %s→%s: /plugin update\033[0m' "${LOADED:0:7}" "${REMOTE:0:7}")
  elif [ -n "$LOCAL" ] && [ "${LOCAL#"$LOADED"}" = "$LOCAL" ]; then
    STALE=$(printf '\033[33m⚠ skills %s→%s: restart\033[0m' "${LOADED:0:7}" "${LOCAL:0:7}")
  fi
fi

MODEL=$(j '.model.display_name')
EFFORT=$(j '.effort.level')
CTX_PCT=$(j '.context_window.used_percentage')
CTX_SIZE=$(j '.context_window.context_window_size')
FIVE_H=$(j '.rate_limits.five_hour.used_percentage')
FIVE_H_RESET=$(j '.rate_limits.five_hour.resets_at')
WEEK=$(j '.rate_limits.seven_day.used_percentage')
WEEK_RESET=$(j '.rate_limits.seven_day.resets_at')

LIMITS=""
if [ -n "$FIVE_H" ]; then
  LIMITS="5h: $(printf '%.0f' "$FIVE_H")% ($(date -r "$FIVE_H_RESET" +%H:%M 2>/dev/null || echo "?"))"
fi
if [ -n "$WEEK" ]; then
  LIMITS="${LIMITS:+$LIMITS | }7d: $(printf '%.0f' "$WEEK")% ($(date -r "$WEEK_RESET" "+%a %H:%M" 2>/dev/null || echo "?"))"
fi

CTX=""
if [ -n "$CTX_PCT" ]; then
  if [ "${CTX_SIZE:-0}" -ge 1000000 ]; then SIZE="$((CTX_SIZE / 1000000))M"; else SIZE="$((${CTX_SIZE:-0} / 1000))k"; fi
  CTX="ctx: $(printf '%.0f' "$CTX_PCT")% of $SIZE"
fi

LINE="[$MODEL${EFFORT:+/$EFFORT}]"
[ -n "$REPO" ] && LINE="$LINE $(printf '\033[38;5;108m%s%s\033[0m' "$REPO" "${WT_SEG:+ $WT_SEG}")"
[ -n "$CTX" ] && LINE="$LINE | $CTX"
[ -n "$LIMITS" ] && LINE="$LINE | $LIMITS"
[ -n "$STALE" ] && LINE="$LINE | $STALE"
echo "$LINE"
