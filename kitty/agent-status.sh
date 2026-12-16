#!/bin/sh
# Color this kitty tab by agent state. Called from Claude Code hooks.
#   thinking: blinking green   waiting: yellow   done: green   off: default
# Selected tab gets the light shade, unselected tabs the dark shade.
[ -n "$KITTY_WINDOW_ID" ] && [ -n "$KITTY_LISTEN_ON" ] || exit 0

match="window_id:$KITTY_WINDOW_ID"
pidfile="${XDG_RUNTIME_DIR:-/tmp}/agent-blink-$KITTY_PID-$KITTY_WINDOW_ID"

green="active_bg=#4caf6a active_fg=#ffffff inactive_bg=#2a5e3b inactive_fg=#ffffff"
yellow="active_bg=#f2c230 active_fg=#1d1d1f inactive_bg=#8a6a10 inactive_fg=#ffffff"
plain="active_bg=NONE active_fg=NONE inactive_bg=NONE inactive_fg=NONE"

color() { kitty @ set-tab-color --match "$match" $1 >/dev/null 2>&1; }

if [ "$1" = blink ]; then
  while :; do color "$green"; sleep .5; color "$plain"; sleep .5; done
fi

# stop any blink already running for this tab
[ -f "$pidfile" ] && kill -- "-$(cat "$pidfile")" 2>/dev/null
rm -f "$pidfile"

case "$1" in
  thinking) setsid "$0" blink </dev/null >/dev/null 2>&1 & echo $! >"$pidfile" ;;
  waiting) color "$yellow" ;;
  done) color "$green" ;;
  *) color "$plain" ;;
esac
