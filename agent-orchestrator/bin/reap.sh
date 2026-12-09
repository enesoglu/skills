#!/usr/bin/env bash
# usage: reap.sh
# Kills leftovers of agent runs and prints machine load. Safe to run any time:
#  - headless test browsers (command line has --headless) whose parent process is gone
#  - disk-wide `find /` runs
#  - listeners on REAP_PORTS that no OpenCode process owns
# On Windows (Git Bash) the work is done by reap.ps1.
. "$(dirname "$0")/lib.sh"
ports=""
if main_checkout >/dev/null 2>&1 && [ -f "${ORCH_DIR:-$(main_checkout)/.orchestration}/orchestrate.env" ]; then
  orch_load; ports=${REAP_PORTS:-}
fi

case $(uname -s) in MINGW*|MSYS*|CYGWIN*)
  ps1=$(native "$SKILL_BIN/reap.ps1")
  if command -v pwsh >/dev/null 2>&1; then sh=pwsh; else sh=powershell.exe; fi
  exec "$sh" -NoProfile -ExecutionPolicy Bypass -File "$ps1" -Ports "$ports" ;;
esac

killed=()
table=$(ps -A -o pid= -o ppid= -o args= 2>/dev/null)
# Headless browsers re-parented to init (parent gone).
while read -r pid ppid args; do
  [ "$ppid" = 1 ] || continue
  case $args in
    *--headless*) kill_tree "$pid"; killed+=("browser $pid") ;;
  esac
done <<< "$table"
# Disk-wide find runs, orphaned or not.
while read -r pid ppid args; do
  case $args in find\ /\ *|*/find\ /\ *) kill "$pid" 2>/dev/null; killed+=("find $pid") ;; esac
done <<< "$table"

if [ -n "$ports" ] && command -v lsof >/dev/null 2>&1; then
  lo=${ports%-*}; hi=${ports#*-}
  for (( port = lo; port <= hi; port++ )); do
    for pid in $(lsof -t -iTCP:"$port" -sTCP:LISTEN 2>/dev/null); do
      chain=""; q=$pid
      for _ in 1 2 3 4 5 6 7 8; do
        q=$(ps -o ppid= -p "$q" 2>/dev/null | tr -d ' '); [ -n "$q" ] && [ "$q" != 1 ] || break
        chain="$chain $(ps -o comm= -p "$q" 2>/dev/null)"
      done
      case $chain in *opencode*) ;; *) kill_tree "$pid"; killed+=("port $port pid $pid") ;; esac
    done
  done
fi

load=$(uptime 2>/dev/null | sed 's/.*load average[s]*: //')
echo "reap: killed [${killed[*]}]; load ${load:-unknown}"
