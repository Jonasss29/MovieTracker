#!/usr/bin/env bash
# Git Bash. Copies the release build into the portable layout, runs the db task,
# runs the counter test without the bundled library, checks DLL dependencies.
set -uo pipefail
cd "$(dirname "$0")/.."
out=../.test-artifacts/phase-1
root=$out/win; broken=$out/win-broken
rm -rf "$root" "$broken"; mkdir -p "$root/app-windows" "$broken"
cp -r build/windows/x64/runner/Release/* "$root/app-windows/"
cp -r "$root/app-windows" "$broken/"; rm "$broken/app-windows/sqlcipher4.dll"

timeout 30 "$root/app-windows/movietracker_spike.exe" --task=db & a=$!
timeout 30 "$broken/app-windows/movietracker_spike.exe" --task=db & b=$!
wait $a; echo "exit code: $?"; wait $b; echo "exit code without bundled library: $?"
grep -vE 'compile options|cipher_settings' "$root/data/report-db.txt"
echo "--- counter test"; grep -E 'FAIL|cipher_version' "$broken/data/report-db.txt" | cut -c1-400

dumpbin=$(ls -d "/c/Program Files/Microsoft Visual Studio/2022/Community/VC/Tools/MSVC/"*/bin/Hostx64/x64/dumpbin.exe | tail -1)
echo "--- VC++ runtime / OpenSSL dependencies"
for f in "$root"/app-windows/*.exe "$root"/app-windows/*.dll; do
  deps=$(MSYS_NO_PATHCONV=1 "$dumpbin" /nologo /dependents "$(cygpath -w "$f")" | tr -d ' \r' | grep -iE '^(msvcp|vcruntime|concrt|api-ms-win-crt|ucrtbase|libcrypto|libssl).*\.dll$' | paste -sd' ')
  echo "$(basename "$f"): ${deps:-none}"
done
echo "--- embedded local paths (matching lines)"
for f in "$root"/app-windows/*.exe "$root"/app-windows/*.dll "$root"/app-windows/data/app.so; do
  echo "$(basename "$f"): user folder $(grep -a -c -iE 'c:.users.' "$f"), project folder $(grep -a -c -i 'c:.dev.movietracker' "$f")"
done
grep -a -oE '(OPENSSLDIR|ENGINESDIR|MODULESDIR): "[^"]*"' "$root/app-windows/sqlcipher4.dll" | sort -u
