#!/usr/bin/env bash
# usage: usage.sh
# Prints the OpenCode Go allowance (rolling 5 h, weekly, monthly) with reset times in UTC and local
# time. Uses the experimental endpoint /api/experimental/usage/limits of the local OpenCode server.
. "$(dirname "$0")/lib.sh"
cd "${TMPDIR:-${TMP:-/tmp}}" || exit 1
json=$(MSYS_NO_PATHCONV=1 opencode api GET /api/experimental/usage/limits 2>/dev/null)
if [ -z "$json" ]; then echo "usage: no answer from 'opencode api' (not logged in to OpenCode Go?)"; exit 1; fi
py=$(pick_python)
if [ -z "$py" ]; then echo "$json"; exit 0; fi
printf '%s' "$json" | "$py" -I -c '
import json, sys, datetime as d
try:
    go = json.load(sys.stdin)["data"]["go"]
except Exception as e:
    sys.exit(f"usage: unexpected answer ({e})")
for k in ("rolling", "weekly", "monthly"):
    v = go.get(k)
    if not v:
        continue
    t = d.datetime.fromtimestamp(v["resetsAt"] / 1000, d.timezone.utc)
    pct, lim, loc = v["percent"], str(v["limited"]).lower(), t.astimezone()
    print(f"{k:8} {pct:>3}%  limited={lim:5}  resets {t:%Y-%m-%d %H:%M} UTC ({loc:%Y-%m-%d %H:%M} local)")
'
