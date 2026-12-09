#!/usr/bin/env bash
# usage: preflight.sh [--probe <provider/model>...]
# One report before a round: tools, repository freshness, running agents, OpenCode Go usage, enabled
# models, leftovers. Lines starting with ✗ need action. --probe sends a one-word prompt to each model
# given (it spends a request per model and leaves a session titled orch-probe).
. "$(dirname "$0")/lib.sh"
ok()  { echo "✓ $*"; }
bad() { echo "✗ $*"; }
info(){ echo "  $*"; }

echo "== tools"
for t in git opencode codex gh; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t $("$t" --version 2>/dev/null | head -1)"
  elif [ "$t" = codex ] || [ "$t" = gh ]; then info "$t not installed (optional)"
  else bad "$t not installed"; fi
done

echo "== project"
orch_load
ok "settings $ORCH_DIR/orchestrate.env"
[ -n "${GATE_CMD:-}" ] && ok "gate: $GATE_CMD" || bad "GATE_CMD is empty"
[ -d "${WORKTREES:-}" ] || info "worktree folder $WORKTREES does not exist yet (created on first git worktree add)"
cd "$ROOT" || exit 1
if git fetch -q 2>/dev/null; then
  base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
  local_main=${base#origin/}
  behind=$(git rev-list --count "$local_main..$base" 2>/dev/null || echo "?")
  ahead=$(git rev-list --count "$base..$local_main" 2>/dev/null || echo "?")
  if ! git rev-parse -q --verify "refs/heads/$local_main" >/dev/null; then info "no local $local_main; start worktrees from $base"
  elif [ "$behind" = 0 ]; then ok "$local_main is up to date with $base (ahead $ahead)"
  else bad "$local_main is $behind behind $base: start worktrees from $base"; fi
else
  bad "git fetch failed (offline or no remote)"
fi
dirty=$(git status --porcelain | wc -l | tr -d ' ')
[ "$dirty" = 0 ] && ok "main checkout clean" || info "main checkout has $dirty changed files"
info "worktrees: $(git worktree list | wc -l | tr -d ' ') (including the main checkout)"

echo "== agents"
if command -v powershell.exe >/dev/null 2>&1; then
  n=$(powershell.exe -NoProfile -Command "@(Get-CimInstance Win32_Process -Filter \"Name='opencode.exe'\" | Where-Object CommandLine -match ' run ').Count" 2>/dev/null | tr -d '\r')
else
  n=$(ps -A -o args= | grep -c '[o]pencode run')
fi
info "opencode run processes alive: ${n:-?}"
bash "$SKILL_BIN/status.sh" 2>/dev/null | tail -n +2 | grep -E 'running|dead|HUNG' | sed 's/^/  /'

echo "== OpenCode Go usage"
bash "$SKILL_BIN/usage.sh" 2>&1 | sed 's/^/  /'

echo "== models"
models=$(opencode models 2>/dev/null | tr -d '\r')
if [ -n "$models" ]; then
  info "enabled: $(printf '%s\n' "$models" | grep -c .) models"
  free=$(printf '%s\n' "$models" | grep -E -i 'free|big-pickle' | tr '\n' ' ')
  info "free: ${free:-none}"
else
  bad "opencode models returned nothing (not logged in?)"
fi

if [ "${1:-}" = --probe ]; then
  shift
  echo "== probes"
  cd "${TMPDIR:-${TMP:-/tmp}}" || exit 1
  for m in "$@"; do
    out=$(timeout 180 opencode run --title orch-probe -m "$m" "Reply with the single word OK" 2>&1 | tr -d '\r' | grep -v '^[[:space:]]*$' | tail -1)
    case $out in *OK*) ok "$m" ;; *) bad "$m: ${out:-no answer}" ;; esac
  done
fi

echo "== leftovers"
bash "$SKILL_BIN/reap.sh" 2>&1 | sed 's/^/  /'
