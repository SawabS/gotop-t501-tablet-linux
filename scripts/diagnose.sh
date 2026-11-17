#!/usr/bin/env bash
# Prints everything useful for a bug report. Paste the output into a GitHub issue.
# Usage: scripts/diagnose.sh
set -u
VID=08f2 PID=6811
SERVICE=gotop-tablet.service
hr() { printf '\n### %s\n' "$*"; }

hr "System"
# shellcheck source=/dev/null
. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-}"
uname -r
echo "Desktop: ${XDG_CURRENT_DESKTOP:-?} / Session: ${XDG_SESSION_TYPE:-?}"

hr "USB device"
if lsusb -d "$VID:$PID" 2>/dev/null; then
    for dev in /sys/bus/usb/devices/*; do
        if [ "$(cat "$dev/idVendor" 2>/dev/null)" != "$VID" ] || [ "$(cat "$dev/idProduct" 2>/dev/null)" != "$PID" ]; then
            continue
        fi
        node="/dev/bus/usb/$(printf '%03d' "$(cat "$dev/busnum")")/$(printf '%03d' "$(cat "$dev/devnum")")"
        echo "Node: $node"
        ls -l "$node"
        if command -v getfacl >/dev/null; then getfacl -p "$node" 2>/dev/null | grep -E '^user:'; fi
        if [ -r "$node" ] && [ -w "$node" ]; then echo "OK: current user can open it"; else echo "PROBLEM: current user cannot open it (udev rule missing? replug the tablet)"; fi
    done
else
    echo "PROBLEM: no $VID:$PID device found. Check the cable/port. Other IDs mean a different chip."
fi

hr "uinput"
if lsmod | grep -q '^uinput'; then echo "module loaded"; else echo "module NOT loaded (sudo modprobe uinput)"; fi
ls -l /dev/uinput 2>&1
if [ -w /dev/uinput ]; then echo "OK: current user can write /dev/uinput"; else echo "PROBLEM: no write access to /dev/uinput"; fi

hr "udev rule"
rules="$(grep -lis '08f2' /etc/udev/rules.d/*.rules 2>/dev/null)"
if [ -n "$rules" ]; then
    for r in $rules; do echo "--- $r"; grep -v '^\s*#' "$r" | grep -v '^\s*$'; done
else
    echo "no rule mentioning 08f2 in /etc/udev/rules.d (run install.sh)"
fi

hr "Driver processes"
pgrep -a v1060p || echo "driver not running"
for p in $(pgrep v1060p); do ps -o pid,%cpu,rss,etime,cmd -p "$p" --no-headers; done

hr "Service"
systemctl --user status "$SERVICE" --no-pager 2>&1 | head -n 12
journalctl --user -u "$SERVICE" -n 20 --no-pager 2>&1

hr "Virtual input devices"
grep -E 'Name="(VINSA|Wacom HID 0357)' /proc/bus/input/devices || echo "none (driver not running?)"

hr "Kernel messages"
journalctl -k -n 400 --no-pager 2>/dev/null | grep -iE '08f2|6811|gotop|T501' | tail -n 10
