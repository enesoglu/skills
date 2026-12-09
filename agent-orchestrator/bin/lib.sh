# Shared helpers for the agent-orchestrator scripts. Source it; do not run it.

SKILL_BIN=${SKILL_BIN:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}
SKILL_DIR=$(dirname "$SKILL_BIN")

# native PATH: a path the agent tools understand (C:/... on Windows, unchanged elsewhere).
native() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }

# main_checkout: the main working tree of the current repository, also from inside a worktree.
main_checkout() {
  local common
  common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
  dirname "$common"
}

# orch_load: find .orchestration/ (or $ORCH_DIR) and source its settings.
orch_load() {
  if [ -z "${ORCH_DIR:-}" ]; then
    local root
    root=$(main_checkout) || { echo "not inside a git repository; cd into the project or set ORCH_DIR" >&2; exit 1; }
    ORCH_DIR="$root/.orchestration"
  fi
  if [ ! -f "$ORCH_DIR/orchestrate.env" ]; then
    echo "missing $ORCH_DIR/orchestrate.env; run $SKILL_BIN/init.sh in the main checkout first" >&2
    exit 1
  fi
  # shellcheck disable=SC1091
  . "$ORCH_DIR/orchestrate.env"
  export ORCH_DIR
  LOGS="$ORCH_DIR/logs"; LOCKS="$ORCH_DIR/locks"
  mkdir -p "$LOGS" "$LOCKS"
}

# mtime FILE: modification time in epoch seconds (GNU and BSD stat).
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# children PID: direct child pids (POSIX systems).
children() { ps -A -o pid= -o ppid= 2>/dev/null | awk -v p="$1" '$2 == p { print $1 }'; }

# kill_tree PID: kill a process and all of its descendants.
kill_tree() {
  local pid=$1 c
  if [ -r "/proc/$pid/winpid" ]; then
    # Git Bash / Cygwin: the Windows process tree is only reachable through taskkill.
    taskkill //F //T //PID "$(cat "/proc/$pid/winpid")" >/dev/null 2>&1
  else
    for c in $(children "$pid"); do kill_tree "$c"; done
  fi
  kill "$pid" 2>/dev/null
}

# pick_python: print a working python interpreter, or nothing.
pick_python() {
  local p
  for p in python3 python; do
    if command -v "$p" >/dev/null 2>&1 && "$p" -c 'import sys' >/dev/null 2>&1; then echo "$p"; return; fi
  done
}
