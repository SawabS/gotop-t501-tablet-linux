#!/usr/bin/env bash
# Guided capture of raw USB packets, for debugging or for adding a new model.
# Runs the driver with V1060P_DEBUG=1 and writes step markers into the log,
# so each packet can be matched to what you were doing.
#
# Usage: scripts/capture-raw.sh [logfile]   (default: ~/tablet-raw.log)
set -u

LOG="${1:-$HOME/tablet-raw.log}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_DIR/driver/target/release/v1060p"
[ -x "$BIN" ] || BIN="$REPO_DIR/bin/v1060p"          # release tarball
[ -x "$BIN" ] || BIN="$HOME/.local/bin/v1060p"
[ -x "$BIN" ] || { echo "Driver binary not found. Build it first (cd driver && cargo build --release)." >&2; exit 1; }
SERVICE=gotop-tablet.service

was_active=0
systemctl --user is-active --quiet "$SERVICE" && was_active=1
DRV_PID=""

cleanup() {
    [ -n "$DRV_PID" ] && kill "$DRV_PID" 2>/dev/null && wait "$DRV_PID" 2>/dev/null
    if [ "$was_active" -eq 1 ]; then
        systemctl --user start "$SERVICE" && echo "Service restarted."
    fi
}
trap cleanup EXIT INT TERM

[ "$was_active" -eq 1 ] && systemctl --user stop "$SERVICE"
pkill -x v1060p 2>/dev/null && sleep 1

: > "$LOG"
echo "### capture started $(date -Is) binary=$BIN" >> "$LOG"
V1060P_DEBUG=1 V1060P_MODE=tablet "$BIN" >> "$LOG" 2>&1 &
DRV_PID=$!
sleep 2
kill -0 "$DRV_PID" 2>/dev/null || { echo "Driver failed to start:"; tail -n 5 "$LOG"; exit 1; }

STEPS=(
  "Hold the pen in the air ABOVE the tablet, not moving, not touching (3 seconds)"
  "Take the pen AWAY from the tablet completely (3 seconds)"
  "Touch the pen tip to the 4 corners of the drawing area: top-left, top-right, bottom-right, bottom-left"
  "Draw one LIGHT stroke"
  "Press as HARD as you ever would and hold for 2 seconds"
  "Hover (don't touch) and press side button 1 (the one CLOSEST to the tip) 3 times"
  "Hover (don't touch) and press side button 2 (the one FARTHER from the tip) 3 times"
  "Pen AWAY from the tablet: press each of the 12 express keys once, row by row, left then right"
  "Pen HOVERING over the drawing area: press express keys E, then B, then B again"
  "Tap each of the 10 icons on the top media strip once, left to right (volume will change)"
)

echo
echo "Capturing to $LOG"
echo "For each step: press Enter, do the action, then press Enter again."
for i in "${!STEPS[@]}"; do
    n=$((i + 1))
    echo
    printf 'Step %d/%d: %s\n' "$n" "${#STEPS[@]}" "${STEPS[$i]}"
    read -r -p "  Enter to START... " _
    echo "### STEP $n START: ${STEPS[$i]}" >> "$LOG"
    read -r -p "  doing it... Enter when DONE " _
    echo "### STEP $n END" >> "$LOG"
done

echo "### capture finished $(date -Is)" >> "$LOG"
echo
echo "Done. $(grep -c '^RAW' "$LOG") distinct packets captured in $LOG"
