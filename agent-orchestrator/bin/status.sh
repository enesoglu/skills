#!/usr/bin/env bash
# usage: status.sh [label...]
# One line per agent log (all logs, or the labels given): state, idle time, final STATUS, flags and
# the last log line. Flags:
#   HUNG?   running, log silent longer than HUNG_IDLE seconds
#   BGJOB   last line is "waiting for N background job"
#   NOEXIT  launcher gone without an "=== exit" line
#   NOSTATUS the run exited 0 without a final STATUS line
#   NOCOMMIT the run says DONE but made no commit (reviews are exempt)
#   OUTSIDE the run changed something outside its worktree (see "=== outside change" lines)
. "$(dirname "$0")/lib.sh"
orch_load
now=$(date +%s)
if [ $# -gt 0 ]; then logs=(); for l in "$@"; do logs+=("$LOGS/$l.log"); done
else shopt -s nullglob; logs=("$LOGS"/*.log); fi
[ ${#logs[@]} -gt 0 ] || { echo "no agent logs in $LOGS"; exit 0; }

printf '%-28s %-9s %6s  %-8s %-14s %s\n' LABEL STATE IDLE STATUS FLAGS LAST
for log in "${logs[@]}"; do
  [ -f "$log" ] || { printf '%-28s missing\n' "$(basename "$log" .log)"; continue; }
  label=$(basename "$log" .log)
  start=$(grep -a -n '^=== start' "$log" | tail -1 | cut -d: -f1)
  run=$(tail -n +"${start:-1}" "$log")
  idle=$(( (now - $(mtime "$log")) / 60 ))
  pidfile="$LOCKS/run-$label.pid"
  alive=0; [ -f "$pidfile" ] && kill -0 "$(cut -d' ' -f1 "$pidfile")" 2>/dev/null && alive=1
  exitline=$(printf '%s\n' "$run" | grep -a '^=== exit' | tail -1)
  if [ -n "$exitline" ]; then state="exit $(echo "$exitline" | awk '{print $3}')"
  elif [ $alive -eq 1 ]; then state=running
  else state=dead; fi
  status=$(printf '%s\n' "$run" | grep -a '^STATUS:' | tail -1 | awk '{print $2}')
  last=$(printf '%s\n' "$run" | grep -a -v -E '^[[:space:]]*(```)?[[:space:]]*$|^=== outside change' | tail -1 | tr -d '\r' | cut -c1-70)
  flags=""
  if [ "$state" = running ] && [ $(( now - $(mtime "$log") )) -ge "${HUNG_IDLE:-1200}" ]; then flags="HUNG? "; fi
  printf '%s\n' "$last" | grep -q 'waiting for [0-9]* background job' && flags="${flags}BGJOB "
  [ "$state" = dead ] && flags="${flags}NOEXIT "
  [ "$state" = "exit 0" ] && [ -z "$status" ] && flags="${flags}NOSTATUS "
  [ "$status" = DONE ] && printf '%s\n' "$run" | grep -a -q '^=== no commit' && flags="${flags}NOCOMMIT "
  printf '%s\n' "$run" | grep -a -q '^=== outside change' && flags="${flags}OUTSIDE"
  printf '%-28s %-9s %5sm  %-8s %-14s %s\n' "$label" "$state" "$idle" "${status:--}" "${flags:--}" "$last"
done
busy=$(find "$LOCKS" -maxdepth 1 -name 'gate*' -type d 2>/dev/null | wc -l | tr -d ' ')
echo "gate slots in use: $busy/${GATE_SLOTS:-1}"
