#!/bin/sh
# Prefer 240 Hz where supported; elsewhere keep Xorg's mode but still set a primary for the i3bar tray.
# shortcut: only one output is configured, revisit when a second monitor is added.
output=$(xrandr --query | awk '$2 == "connected" && $3 == "primary" { print $1; exit }')
[ -n "$output" ] || output=$(xrandr --query | awk '$2 == "connected" { print $1; exit }')
[ -z "$output" ] && exit 0
xrandr --output "$output" --primary --mode 1920x1080 --rate 239.964 2>/dev/null ||
    xrandr --output "$output" --primary
