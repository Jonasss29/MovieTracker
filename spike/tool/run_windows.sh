#!/usr/bin/env bash
# Git Bash: copies the release build into the portable layout and runs tasks one by one.
set -uo pipefail
cd "$(dirname "$0")/.."
root=../.test-artifacts/phase-1/win
rm -rf "$root"; mkdir -p "$root/app-windows"
cp -r build/windows/x64/runner/Release/* "$root/app-windows/"
for task in "$@"; do
  timeout 120 "$root/app-windows/movietracker_spike.exe" "--task=$task" 2>/dev/null
  echo "== $task (exit $?)"; cat "$root/data/report-$task.txt"
done
