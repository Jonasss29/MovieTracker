#!/bin/sh
# Builds for Windows: tool/build.sh [profile|release]
# Always enters the folder through the same path. Flutter treats "c:\..." and "C:\..." as two builds and
# deletes the generated files of the other one, after which the build fails until "flutter clean".
here=$(cd "$(dirname "$0")/.." && pwd)
cd / && cd "$here" || exit 1
flutter build windows --"${1:-profile}" --no-pub 2>&1 | grep -E "error|warning|Built|failed" | cut -c1-250
