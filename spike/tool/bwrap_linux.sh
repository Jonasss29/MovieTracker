#!/usr/bin/env bash
# WSL: runs the app where only the portable folder is writable.
set -uo pipefail
root="$HOME/portable"; rm -rf "$root/data"
timeout 60 bwrap --ro-bind / / --dev-bind /dev /dev --proc /proc --bind "$root" "$root" \
  "$root/app-linux/movietracker_spike" --task=db 2>"$HOME/bwrap-stderr.txt"
echo "bwrap, everything else read-only: exit $?"; tail -1 "$root/data/report-db.txt"
grep -vE '^$' "$HOME/bwrap-stderr.txt" | head -8
