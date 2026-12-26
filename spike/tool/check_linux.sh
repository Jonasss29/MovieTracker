#!/usr/bin/env bash
# Runs a spike task from the portable layout and inspects the bundled libraries.
set -uo pipefail
app="$HOME/portable/app-linux"
rm -rf "$HOME/portable/data"
timeout 40 "$app/movietracker_spike" --task=db 2>"$HOME/portable/stderr.txt"
echo "exit code: $?"
cat "$HOME/portable/data/report-db.txt" | grep -v 'compile options'
echo "--- stderr"; head -5 "$HOME/portable/stderr.txt"
for f in "$app/movietracker_spike" "$app"/lib/*.so; do
  echo "== $(basename "$f")"
  readelf -d "$f" | grep -E 'NEEDED|RUNPATH|RPATH' | sed 's/.*\[/  /; s/\]//' | paste -sd' '
  for s in GLIBC GLIBCXX; do
    echo "  max $s: $(objdump -T "$f" | grep -oE "${s}_[0-9.]+" | sort -uV | tail -1)"
  done
done
echo "--- unresolved libraries"; ldd "$app/movietracker_spike" "$app"/lib/*.so | grep 'not found' || echo none

echo "--- counter test: bundled library missing"
broken="$HOME/portable-broken"; rm -rf "$broken"; mkdir -p "$broken"
cp -r "$app" "$broken/app-linux"; rm "$broken/app-linux/lib/libsqlcipher4.so"
ls /lib/x86_64-linux-gnu/libsqlite3.so* 2>/dev/null
timeout 40 "$broken/app-linux/movietracker_spike" --task=db 2>/dev/null; echo "exit code: $?"
grep -E 'FAIL|cipher_version' "$broken/data/report-db.txt" | cut -c1-300
