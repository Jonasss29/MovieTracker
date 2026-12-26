#!/usr/bin/env bash
# WSL: lists everything the app changes outside the portable folder.
set -uo pipefail
root="$HOME/portable"; app="$root/app-linux/movietracker_spike"
trace() { # mode
  local log="$HOME/trace-$1.txt"; rm -rf "$root/data"
  timeout 90 strace -f -qq --seccomp-bpf \
    -e trace=open,openat,creat,mkdir,mkdirat,unlink,unlinkat,rename,renameat,renameat2,symlink,symlinkat,link,linkat,truncate,mknod,mknodat,chmod,fchmodat,utimensat \
    -o "$log" "$app" --task=db "--redirect=$1" 2>/dev/null
  echo "== redirect=$1 (exit $?, $(wc -l <"$log") calls)"
  grep -v ' = -1 ' "$log" \
    | grep -E 'O_WRONLY|O_RDWR|O_CREAT|O_TMPFILE|^[0-9]+ +(mk|unlink|rename|sym|link|trunc|chmod|fchmod|utimens|creat)' \
    | grep -vE '"(/dev/|/proc/)' | sed -E 's/^[0-9]+ +//' \
    | grep -vF "\"$root/" | sort | uniq -c | sort -rn | head -40
  echo "   inside data/runtime:"; (cd "$root" && find data/runtime -mindepth 1 2>/dev/null | head -20 | sed 's/^/     /')
}
for mode in "$@"; do trace "$mode"; done
