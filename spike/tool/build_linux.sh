#!/usr/bin/env bash
# Copies the working tree into WSL and builds there. Never commit from the copy.
# Usage (from Git Bash): wsl -d Ubuntu-22.04 -- bash -l /mnt/c/.../spike/tool/build_linux.sh [flutter build args]
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd)"
dst="$HOME/build/spike"
mkdir -p "$dst"
tar -C "$src" --exclude=./build --exclude=./.dart_tool --exclude=ephemeral -cf - . | tar -C "$dst" -xf -
cd "$dst"
flutter --no-version-check build linux --release "$@"

# Portable layout: <root>/app-linux next to <root>/data
root="$HOME/portable"
rm -rf "$root/app-linux"
mkdir -p "$root"
cp -r build/linux/x64/release/bundle "$root/app-linux"
find "$root/app-linux" -type f | sed "s|$root/||" | sort
