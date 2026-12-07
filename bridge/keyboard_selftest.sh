#!/bin/bash
# Prove that synthetic typing reaches a real app, and say which mechanism works.
# Results go to /tmp/shots/keyboard.txt so a failed run is still diagnosable.
set -u
OUT=/tmp/shots/keyboard.txt
: > "$OUT"

say() { echo "$*" | tee -a "$OUT"; }

osascript -e 'tell application "Safari" to activate' >/dev/null 2>&1 || true
sleep 4

check() {
  local label="$1"
  /tmp/fminput key 37 1048576 >/dev/null 2>&1   # Cmd+L: focus the address field
  sleep 1
  shift
  "$@" >/dev/null 2>&1
  sleep 1
  local got
  got=$(/tmp/fminput axread 2>/dev/null)
  say "$label -> ${got:-<none>}"
}

check "cg-to-pid   " /tmp/fminput type "fmselftest"
check "osascript   " osascript -e 'tell application "System Events" to keystroke "osascripttest"'

# Clean up the address field and hand the screen back to FreeMilk.
osascript -e 'tell application "System Events" to key code 53' >/dev/null 2>&1 || true
/tmp/fminput activate >/dev/null 2>&1 || true
osascript -e 'tell application "FreeMilk" to activate' >/dev/null 2>&1 || true
sleep 2
say "frontmost: $(/tmp/fminput frontmost 2>/dev/null | tr '\n' ' ')"
