# OpenCode reference

Facts observed with OpenCode v2.3 on Windows (Git Bash) and the OpenCode Go plan. Re-check them after an upgrade: run `opencode <command> --help` and `opencode debug config --standalone`.

## Running agents

- `opencode run [--standalone] [--auto] [-s <id> | --title <t>] -m <provider/model#variant> "<message>"`.
- `--auto` approves every permission that is not explicitly denied; deny rules still apply. `subagent` and `question` are denied in the agent config, so a headless run never waits for input.
- `--standalone` gives each run its own server, so `OPENCODE_CONFIG=<file>` applies to that run only. Verify the merged config with `OPENCODE_CONFIG=<file> opencode debug config --standalone`.
- Session ids must start with `ses`. `-s <id>` continues a session (or creates it). Free `opencode/*` routes refuse a new explicit id with a misleading `Free usage limit reached`, so the launcher creates sessions with `--title <label>` and finds the id later in `opencode session list` (tab-separated: id, title, updated; lines may end in `\r`).
- Sessions are listed per git repository: all worktrees share one list, so titles (labels) must be unique.
- Variants are probed, not listed: an invalid one fails with `Variant unavailable for <model>: <name>`.
- `opencode models` lists the models enabled for the account. `~/.cache/opencode/models.json` is the full catalog with prices and context sizes, including models you cannot use.
- `opencode stats --days 0 --models` shows local token use per model (not the plan allowance).
- Git Bash rewrites arguments that start with `/` into Windows paths; prefix `MSYS_NO_PATHCONV=1` for API paths.

## The usage API (OpenCode Go)

`MSYS_NO_PATHCONV=1 opencode api GET /api/experimental/usage/limits` returns `data.go.{rolling,weekly,monthly}` with `percent`, `limited` and `resetsAt` (epoch ms). `bin/usage.sh` prints it. The endpoint is experimental and may change.

How the Go allowance works: all paid Go models share one allowance. A request costs its token price divided by that model's monthly equivalent, so expensive models drain it many times faster. Caps: rolling 5 hours = 20% of the month, weekly = 50% (reset Monday 00:00 UTC), monthly = 100%. Cached input counts at the cache-read price. Switching models resets nothing. Read the live monthly equivalents in the OpenCode Console before a paid round; promotions change them.

## Config keys that matter

```jsonc
{
  "warming": false,
  // Models that advertise a huge window never trigger auto-compaction; cap them.
  "provider": { "opencode-go": { "models": { "<model>": { "limit": { "context": 160000, "output": 32000 } } } } },
  "compaction": { "auto": true, "background": false },
  // Titles and compaction summaries on a free model, so they cost no paid allowance.
  "agents": { "title": { "model": "<free model>" }, "compaction": { "model": "<free model>" } }
}
```

## Permissions (v2 format)

`permissions` is an ordered list of `{ "action", "resource", "effect" }`; the last matching rule wins. Actions seen: `read`, `edit`, `glob`, `grep`, `shell`, `external_directory`, `webfetch`, `websearch`, `subagent`, `question`. Internal paths are relative to the agent's cwd (its worktree); external paths are absolute (`C:/...` on Windows). The older v1 `permission` map with a `bash` key is not read by v2.

Shell rules match the command text only. They stop accidents, not a determined command: `python -c "..."` still runs with the user's full rights. Real isolation needs an OS boundary (WSL2 or a separate user, container).

## Error messages

| Message | Meaning |
| --- | --- |
| `OpenCode Go 5 hour usage limit reached` | Rolling Go window used up, for every paid model. Wait for `resetsAt`. |
| `Free usage limit reached` | Daily free cap (HTTP 429, resets near 00:00 UTC), or a free route refusing an explicit new session id. Probe the model once without `-s` to tell them apart. |
| `Rate limit exceeded. Please try again later.` | Throughput cap; OpenCode retries by itself. Repeated for many minutes = stop that model for the day. |
| `Insufficient balance` | Pay-as-you-go Zen model with no credits. |
| `Model unavailable: <model>` | Not enabled for the account, or removed. Free models come and go. |
| `hosted outside Europe and the United States` / `trains on request data` | A Console privacy setting blocks the model; only the user can change it. |
| `Transport: ECONNRESET` | Network drop; every running agent dies at once. Sessions keep their history: relaunch each label with `templates/resume.md`, staggered by ~20 s. |
| `Cancelled a request for input this run cannot answer` after `STATUS: DONE` | Harmless; the wrapper exits 1. |
