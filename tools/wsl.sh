#!/usr/bin/env bash
# Runs a command on a copy of the working tree inside WSL, because Flutter
# cannot share build folders between Windows and Linux. From the repo root:
#   wsl -d Ubuntu-22.04 -- bash -l tools/wsl.sh dart run tools/bin/check.dart
set -euo pipefail
cd "$(dirname "$0")/.."
copy="$HOME/build/movietracker"
mkdir -p "$copy"
rsync -a --delete --exclude build --exclude .dart_tool --exclude ephemeral \
  app packages tools pubspec.yaml pubspec.lock analysis_options.yaml LICENSE.md \
  "$copy/"
cd "$copy"
flutter pub get --enforce-lockfile > /dev/null
exec "$@"
