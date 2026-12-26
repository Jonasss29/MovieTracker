#!/usr/bin/env bash
# WSL, as root: waits for the idle app, then asks logind to lock all sessions.
flag=/home/dev/portable/ready-for-lock; rm -f $flag
for _ in $(seq 300); do [ -e $flag ] && break; sleep 0.2; done
rm -f $flag; loginctl lock-sessions; sleep 1; loginctl unlock-sessions
