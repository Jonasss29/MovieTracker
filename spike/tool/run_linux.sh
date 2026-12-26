#!/usr/bin/env bash
# WSL: runs tasks one by one from the portable layout made by build_linux.sh.
set -uo pipefail
rm -rf "$HOME/portable/data"
for task in "$@"; do
  timeout 120 "$HOME/portable/app-linux/movietracker_spike" "--task=$task" 2>/dev/null
  echo "== $task (exit $?)"; cat "$HOME/portable/data/report-$task.txt"
done
