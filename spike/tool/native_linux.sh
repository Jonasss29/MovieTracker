#!/usr/bin/env bash
# WSL: clipboard hint seen by a second process, logind signals, window position,
# locked memory. Needs to be started as user dev; "lock" is sent by the caller.
set -uo pipefail
root="$HOME/portable"; app="$root/app-linux/movietracker_spike"; rm -rf "$root/data"
show() { echo "== $1"; grep -vE ' (mode|os|dart): ' "$root/data/report-$1.txt"; }
"$app" --task=copy-secret 2>/dev/null & first=$!
sleep 3; timeout 20 "$app" --task=clip-read 2>/dev/null; wait $first
show copy-secret; show clip-read
for t in window-save window-check; do timeout 20 "$app" --task=$t 2>/dev/null; show $t; done
timeout 30 "$app" --task=idle --hold=8 2>/dev/null & idle=$!
sleep 3; touch "$HOME/portable/ready-for-lock"; wait $idle
echo "== logind signals"; cat "$root/data/events.txt" 2>/dev/null || echo "none received"
