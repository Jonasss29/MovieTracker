#!/bin/sh
# Draws the app and compares it with the draft: tool/pictures.sh [names to compare]
cd "$(dirname "$0")/.." || exit 1
root=$(cd .. && pwd -W 2>/dev/null || pwd); art="$root/.test-artifacts/runde-6"
mkdir -p "$art/app"
flutter test --no-pub test/pictures_test.dart --dart-define=OUT="$art/app" > "$art/pictures.log" 2>&1
grep -E "overflowed|Exception|Error:" "$art/pictures.log" | sort | uniq -c
tail -1 "$art/pictures.log"
(cd ../local/design/werkzeuge && timeout 60 node vergleich.mjs 9961 "$art/app" "$art/vergleich" "$@")
