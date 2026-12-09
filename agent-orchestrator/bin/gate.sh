#!/usr/bin/env bash
# usage: gate.sh   (run in a worktree)
# Runs GATE_CMD with at most GATE_SLOTS gates at a time across all worktrees, under GATE_TIMEOUT.
# Full output goes to .gate.log in the worktree (excluded from git); only a summary is printed, so
# agent contexts stay small. Afterwards reap.sh removes leftovers such as headless test browsers.
. "$(dirname "$0")/lib.sh"
orch_load
[ -n "${GATE_CMD:-}" ] || { echo "GATE: not configured (set GATE_CMD in $ORCH_DIR/orchestrate.env)"; exit 2; }
log="$(native "$(pwd)")/.gate.log"
exclude=$(git rev-parse --git-path info/exclude)
grep -qx '.gate.log' "$exclude" 2>/dev/null || echo '.gate.log' >> "$exclude"

while :; do
  for (( i = 1; i <= ${GATE_SLOTS:-1}; i++ )); do
    slot="$LOCKS/gate$i"
    if mkdir "$slot" 2>/dev/null; then
      echo "$$ $(pwd)" > "$slot/owner"
      trap 'rm -rf "$slot"' EXIT INT TERM
      sha=$(git rev-parse --short HEAD)
      timeout "${GATE_TIMEOUT:-3600}" bash -c "$GATE_CMD" > "$log" 2>&1; rc=$?
      bash "$SKILL_BIN/reap.sh" >> "$log" 2>&1
      if [ $rc -eq 0 ]; then
        echo "GATE: green @ $sha (exit 0). Full log: $log"
        tail -5 "$log"
      else
        [ $rc -eq 124 ] && echo "GATE: timed out after ${GATE_TIMEOUT:-3600}s"
        echo "GATE: red @ $sha (exit $rc). Full log: $log"
        echo "--- failure lines ---"
        grep -a -n -E -- '--- FAIL|^FAIL|FAILED|panic:|Error:|error:|[✗×✕]|AssertionError|Traceback' "$log" | head -60
        echo "--- last 40 lines ---"
        tail -40 "$log"
        echo "(Read more of $log with offset/limit only where needed.)"
      fi
      exit $rc
    fi
  done
  # Free slots whose owner died.
  for d in "$LOCKS"/gate*; do
    [ -f "$d/owner" ] || continue
    kill -0 "$(cut -d' ' -f1 "$d/owner")" 2>/dev/null || rm -rf "$d"
  done
  echo "gate: all ${GATE_SLOTS:-1} slots busy, waiting..." >&2
  sleep 20
done
