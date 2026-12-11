#!/usr/bin/env bash
# usage: launch.sh <label> <worktree> <provider/model[#variant]> <brief-file>
# Runs one OpenCode agent on a brief, logging to .orchestration/logs/<label>.log. Run it as a
# background command; it exits when the agent run ends.
#  - Session per label: the first run creates a session titled <label>; later runs continue it.
#  - Startup watchdog: no session activity within STARTUP_WATCH seconds -> kill and retry once
#    (exit 99 if it hangs twice).
#  - Post-finish watchdog: STATUS printed, log ends with "waiting for N background job" and is idle
#    for DONE_IDLE seconds -> kill the tree (the agent is done; a leftover job keeps it alive).
#  - MAX_RUNTIME > 0 kills runs that take longer.
set -u
# bash reads scripts while running them, so editing this file would break running launches.
# Run from a private copy instead.
if [ -z "${ORCH_LAUNCH_COPY:-}" ]; then
  export SKILL_BIN; SKILL_BIN=$(cd "$(dirname "$0")" && pwd)
  copy=$(mktemp "${TMPDIR:-/tmp}/orch-launch.XXXXXX")
  cp "$0" "$copy"
  ORCH_LAUNCH_COPY="$copy" exec bash "$copy" "$@"
fi
trap 'rm -f "$ORCH_LAUNCH_COPY"' EXIT
. "$SKILL_BIN/lib.sh"

[ $# -eq 4 ] || { sed -n '2p' "$SKILL_BIN/launch.sh" >&2; exit 2; }
label=$1; wt=$2; model=$3; brief=$4
case $label in *[!A-Za-z0-9._-]*|'') echo "label may contain only A-Z a-z 0-9 . _ -" >&2; exit 2 ;; esac
case $brief in *[\<\>\"\'\`\$]*) echo "brief path must not contain < > quotes \` or \$" >&2; exit 2 ;; esac
[ -f "$brief" ] || { echo "brief not found: $brief" >&2; exit 2; }
cd "$wt" || { echo "worktree not found: $wt" >&2; exit 2; }
own=$(native "$(pwd)")
orch_load

log="$LOGS/$label.log"; touch "$log"
pidfile="$LOCKS/run-$label.pid"
if [ -f "$pidfile" ] && kill -0 "$(cut -d' ' -f1 "$pidfile")" 2>/dev/null; then
  echo "label $label is already running (pid $(cut -d' ' -f1 "$pidfile"))" >&2; exit 3
fi
echo "$$ $own" > "$pidfile"
snap="$LOCKS/outside-$label"
trap 'rm -f "$ORCH_LAUNCH_COPY" "$pidfile" "$snap".before "$snap".after' EXIT
# Detection, not prevention: shell commands can write anywhere the user can. Record what this
# agent must leave alone and report any change when the run ends.
outside_snapshot "$own" "$brief" > "$snap.before"
# Reviews end without commits; any other run that makes none is marked for status.sh.
head0=$(git rev-parse HEAD 2>/dev/null)
grep -q -E '^# (Review brief|Second review)' "$brief" && head0=

export OPENCODE_CONFIG="$ORCH_DIR/opencode-agent.jsonc"
for p in ${UNSET_ENV_PREFIXES:-}; do
  for v in $(env | grep -o -E "^${p}[A-Za-z0-9_]*" || true); do unset "$v"; done
done
for kv in ${AGENT_ENV:-}; do export "${kv?}"; done

msg="Read the file $(native "$brief") and follow it exactly. Shared rules: $(native "$ORCH_DIR")/briefs/_common.md"
sess() { opencode session list 2>/dev/null | tr -d '\r' | awk -F'\t' -v t="$label" '$2 == t { print $1 "\t" $3; exit }'; }
stamp() { date -u +%FT%TZ; }
finish() { # exit-code [note]
  outside_snapshot "$own" "$brief" > "$snap.after"
  outside_changes "$snap.before" "$snap.after" | head -20 | sed 's/^/=== outside change: /' >> "$log"
  if [ -n "$head0" ] && [ "$(git rev-parse HEAD 2>/dev/null)" = "$head0" ]; then
    echo "=== no commit: HEAD is still $head0" >> "$log"
  fi
  echo "=== exit $1 $(stamp)${2:+ $2}" >> "$log"
  exit "$1"
}

for attempt in 1 2; do
  before=$(sess); sid=${before%%$'\t'*}
  if [ -n "$sid" ]; then sarg=(-s "$sid"); else sarg=(--title "$label"); fi
  startline=$(( $(wc -l < "$log" 2>/dev/null || echo 0) + 1 ))
  echo "=== start $(stamp) label=$label session=${sid:-new} model=$model attempt=$attempt brief=$brief cwd=$wt" >> "$log"
  opencode run --standalone --auto "${sarg[@]}" -m "$model" "$msg" >> "$log" 2>&1 &
  pid=$!
  t0=$(date +%s)

  started=0
  for (( i = 0; i < ${STARTUP_WATCH:-180}; i += 15 )); do
    sleep 15
    kill -0 "$pid" 2>/dev/null || { started=1; break; }
    now=$(sess)
    if [ -n "$now" ] && [ "$now" != "$before" ]; then started=1; break; fi
  done

  if [ $started -eq 1 ]; then
    while kill -0 "$pid" 2>/dev/null; do
      sleep 30
      if [ "${MAX_RUNTIME:-0}" -gt 0 ] && [ $(( $(date +%s) - t0 )) -ge "$MAX_RUNTIME" ]; then
        echo "=== max-runtime watchdog: ${MAX_RUNTIME}s reached, killing pid $pid" >> "$log"
        kill_tree "$pid"; break
      fi
      # All three must hold: a STATUS line alone can come from an agent printing a review file.
      if tail -n +"$startline" "$log" | grep -a -q '^STATUS:' &&
         tail -n 3 "$log" | grep -a -q 'waiting for [0-9]* background job' &&
         [ $(( $(date +%s) - $(mtime "$log") )) -ge "${DONE_IDLE:-300}" ]; then
        echo "=== post-finish watchdog: STATUS printed, log idle ${DONE_IDLE:-300}s, killing pid $pid" >> "$log"
        kill_tree "$pid"; break
      fi
    done
    wait "$pid"; rc=$?
    finish $rc
  fi

  echo "=== startup watchdog: no session activity after ${STARTUP_WATCH:-180}s, killing pid $pid (attempt $attempt)" >> "$log"
  kill_tree "$pid"
  wait "$pid" 2>/dev/null
done
finish 99 "(startup hung twice)"
