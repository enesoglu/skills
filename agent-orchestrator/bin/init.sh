#!/usr/bin/env bash
# usage: init.sh [--worktrees DIR]
# Run in the project's main checkout. Creates .orchestration/ (excluded from git) with settings,
# state files, the shared agent rules and the agent permission config. Safe to run again: existing
# files are kept, so your edits survive.
set -eu
. "$(dirname "$0")/lib.sh"

root=$(main_checkout) || { echo "run init.sh inside a git repository" >&2; exit 1; }
root=$(native "$root")
worktrees="$(dirname "$root")/$(basename "$root")-wt"
while [ $# -gt 0 ]; do
  case $1 in
    --worktrees) worktrees=$(native "$2"); shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
orch="$root/.orchestration"
mkdir -p "$orch"/{briefs,logs,locks,progress,reviews}

tmp=$(native "${TMPDIR:-${TMP:-/tmp}}")
render() { # template destination
  if [ -e "$2" ]; then echo "kept     $2"; return; fi
  sed -e "s|{{ROOT}}|$root|g" -e "s|{{ORCH_DIR}}|$orch|g" -e "s|{{WORKTREES}}|$worktrees|g" \
      -e "s|{{SKILL_DIR}}|$(native "$SKILL_DIR")|g" -e "s|{{SKILL_BIN}}|$(native "$SKILL_BIN")|g" \
      -e "s|{{TMP}}|$tmp|g" -e "s|{{HOME}}|$(native "$HOME")|g" "$1" > "$2"
  echo "created  $2"
}
render "$SKILL_DIR/config/orchestrate.env"      "$orch/orchestrate.env"
render "$SKILL_DIR/config/opencode-agent.jsonc" "$orch/opencode-agent.jsonc"
render "$SKILL_DIR/templates/common.md"         "$orch/briefs/_common.md"
render "$SKILL_DIR/templates/STATE.md"          "$orch/STATE.md"
if [ ! -e "$orch/FINDINGS.md" ]; then
  printf '# Findings\n\nWhat this project taught the orchestrator: date, observed fact, fix.\n' > "$orch/FINDINGS.md"
  echo "created  $orch/FINDINGS.md"
fi

exclude=$(git rev-parse --path-format=absolute --git-common-dir)/info/exclude
mkdir -p "$(dirname "$exclude")"
grep -qx '.orchestration/' "$exclude" 2>/dev/null || { echo '.orchestration/' >> "$exclude"; echo "excluded .orchestration/ in $exclude"; }

. "$orch/orchestrate.env"
[ -n "${GATE_CMD:-}" ] || echo "TODO     set GATE_CMD in $orch/orchestrate.env"
echo "worktrees go to $worktrees"
