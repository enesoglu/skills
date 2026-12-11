#!/usr/bin/env bash
# usage: gate.sh [--force]   (run in a worktree)
# Runs GATE_CMD with at most GATE_SLOTS gates at a time across all worktrees, under GATE_TIMEOUT.
# Full output goes to .gate.log in the worktree (excluded from git); only a summary is printed, so
# agent contexts stay small. Afterwards reap.sh removes leftovers such as headless test browsers.
# A commit is green only if the worktree was clean: with uncommitted changes a passing run exits 3.
# The result is recorded under the commit's tree and GATE_CMD, and content that is green is not run
# again. --force runs it anyway; use it when something git does not track changed (dependencies,
# services) and for the last run before integrating.
. "$(dirname "$0")/lib.sh"
force=0
case ${1:-} in
  '') ;;
  --force) force=1 ;;
  *) echo "usage: gate.sh [--force]" >&2; exit 2 ;;
esac
orch_load
[ -n "${GATE_CMD:-}" ] || { echo "GATE: not configured (set GATE_CMD in $ORCH_DIR/orchestrate.env)"; exit 2; }
log="$(native "$(pwd)")/.gate.log"
exclude=$(git rev-parse --git-path info/exclude)
grep -qx '.gate.log' "$exclude" 2>/dev/null || echo '.gate.log' >> "$exclude"

results="$ORCH_DIR/gate-results"; mkdir -p "$results"
cmdsum=$(printf '%s' "$GATE_CMD" | cksum | cut -d' ' -f1)
# state: "<tree> <head>" of a clean worktree, or nothing when it has uncommitted changes. A failing
# git status must count as dirty, never as clean.
state() {
  local st
  st=$(git status --porcelain) || return 0
  [ -z "$st" ] || return 0
  printf '%s %s\n' "$(git rev-parse 'HEAD^{tree}')" "$(git rev-parse HEAD)"
}
skip_if_green() {
  local s f
  [ $force -eq 0 ] || return 0
  s=$(state); [ -n "$s" ] || return 0
  f="$results/${s%% *}-$cmdsum"
  grep -q '^green' "$f" 2>/dev/null || return 0
  echo "GATE: green @ $(git rev-parse --short HEAD) (not run again; same content passed: $(cat "$f")). --force runs it."
  exit 0
}
skip_if_green

while :; do
  for (( i = 1; i <= ${GATE_SLOTS:-1}; i++ )); do
    slot="$LOCKS/gate$i"
    if mkdir "$slot" 2>/dev/null; then
      echo "$$ $(pwd)" > "$slot/owner"
      trap 'rm -rf "$slot"' EXIT INT TERM
      skip_if_green   # another gate may have passed this content while we waited
      sha=$(git rev-parse --short HEAD); before=$(state)
      timeout "${GATE_TIMEOUT:-3600}" bash -c "$GATE_CMD" > "$log" 2>&1; rc=$?
      bash "$SKILL_BIN/reap.sh" >> "$log" 2>&1
      after=$(state)
      if [ $rc -eq 0 ] && { [ -z "$before" ] || [ "$before" != "$after" ]; }; then
        if [ -z "$before" ]; then why="the worktree had uncommitted changes"
        else why="files or HEAD changed during the run"; fi
        echo "GATE: passed but NOT green @ $sha: $why. Commit and run again. Full log: $log"
        git status --short | head -20
        rc=3
      elif [ $rc -eq 0 ]; then
        echo "green @ $sha $(date -u +%FT%TZ)" > "$results/${before%% *}-$cmdsum"
        echo "GATE: green @ $sha (exit 0). Full log: $log"
        tail -5 "$log"
      else
        # A failure outdates any earlier pass of this content (flaky test, changed environment).
        [ -z "$before" ] || echo "red @ $sha $(date -u +%FT%TZ)" > "$results/${before%% *}-$cmdsum"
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
