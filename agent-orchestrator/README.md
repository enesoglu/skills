# agent-orchestrator

A skill that turns a Claude Code session into the **orchestrator** of cheap OpenCode coding agents, with Codex and Claude subagents as an escalation path for important work. It comes with the scripts that make long unattended rounds survivable: launching, watchdogs, a serialised verification gate, cleanup, usage checks.

It was distilled from real multi-day rounds on a production codebase. Every rule exists because something went wrong without it; [reference/lessons.md](reference/lessons.md) lists what happened and the guard for each.

## What it does

- **Escalation ladder.** Free OpenCode models for narrow work, paid OpenCode models for main implementation, Codex and Claude subagents only for hard reviews, investigations and risky changes. The orchestrator asks you before it spends your Codex or Claude limits.
- **Budget guards.** Measure one agent before scaling, read the OpenCode Go allowance before each paid launch, cap context growth, keep test output out of agent contexts.
- **Hang handling.** Startup watchdog with one retry, a post-finish watchdog for runs that hang on leftover background jobs, optional max runtime, a status table that flags silent runs and runs that claim success without a result.
- **Quality gates.** A reviewer that is not the implementer, a gate result that counts only when the reviewer or orchestrator ran it, the orchestrator reading every diff. Review depth follows the risk set in the brief, and content that already passed the gate is not tested again.
- **Containment.** Agents work in their own git worktrees, commit locally only, and run under an OpenCode permission config that denies pushing, merging, worktree changes, `.env` reads and destructive commands. The launcher also reports any change an agent's run left outside its worktree.
- **State outside the context.** `STATE.md` and `FINDINGS.md` let a fresh session resume a round after `/clear`, a crash or a usage limit.

## Requirements

- [Claude Code](https://claude.com/claude-code) for the orchestrator.
- [OpenCode](https://opencode.ai) logged in (the usage check targets the OpenCode Go plan; free models work without it).
- bash (Git Bash on Windows), git 2.31+, Python 3 for the usage report (optional).
- Optional: the [Codex plugin for Claude Code](https://github.com/openai/codex-plugin-cc) or the Codex CLI.

Tested on Windows 11 with Git Bash and OpenCode v2.3. The POSIX paths (Linux, macOS) are written but less exercised.

## Install

```bash
# personal skill, available in every project
cp -r agent-orchestrator ~/.claude/skills/
```

Optional: add `reference/local.md` next to `SKILL.md` with your own accounts, budget rules and model notes. The skill reads it first and it is git-ignored in this repository.

## Quick start

In the project you want to work on, ask Claude Code:

> Orchestrate these three tasks with OpenCode agents: ...

The skill then:

1. runs `bin/init.sh`, which creates `.orchestration/` (excluded from git) with `orchestrate.env`, state files, the shared agent rules and the permission config, and asks you for the gate command (what CI runs);
2. runs `bin/preflight.sh`: tools, repository freshness, running agents, OpenCode Go usage, enabled free models, leftovers;
3. asks you once for the budget mode, a usage line to stop at, and permission to kill the agent processes it launches;
4. writes a brief per task, creates a worktree per task, and launches agents with `bin/launch.sh` in the background;
5. watches with `bin/status.sh`, has each result reviewed, reads the diffs, and integrates following your repository's rules.

## Scripts

| Script | Purpose |
| --- | --- |
| `bin/init.sh` | Create `.orchestration/` in the main checkout (idempotent). |
| `bin/preflight.sh [--probe <model>...]` | Pre-round report; `--probe` sends a one-word prompt to each model. |
| `bin/launch.sh <label> <worktree> <model> <brief>` | Run one agent on a brief with watchdogs; log in `.orchestration/logs/<label>.log`. |
| `bin/status.sh [label...]` | State, idle time, final `STATUS` and hang flags per agent. |
| `bin/gate.sh [--force]` | Run the project's gate command with a concurrency limit and a compact summary. Skips content that already passed unless `--force`. |
| `bin/usage.sh` | OpenCode Go allowance: rolling 5 h, weekly, monthly, with reset times. |
| `bin/reap.sh` | Kill orphaned headless browsers, disk-wide `find` runs and leftover dev servers. |

## Layout

```
agent-orchestrator/
  SKILL.md               the orchestrator's instructions
  reference/             OpenCode facts, escalation, lessons learned
  templates/             shared agent rules, brief, review, resume, STATE.md
  config/                orchestrate.env and the OpenCode permission config (rendered by init.sh)
  bin/                   the scripts above
```

## Limits and cautions

- OpenCode's permission rules restrict its file tools and match shell commands by text. A shell command still runs with your user's rights. For real isolation run the agents in WSL2, a container or under a separate OS user.
- The usage report uses an experimental OpenCode endpoint that may change.
- Free models come and go and have daily caps. Respect the providers' terms: no extra accounts or route switching to get around limits.
- Codex and Claude subagents spend your own subscription limits; the orchestrator asks first, but the decision is yours.
