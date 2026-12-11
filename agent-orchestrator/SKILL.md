---
name: agent-orchestrator
description: Run this session as the orchestrator of OpenCode coding agents, escalating to Codex or Claude subagents for important work. Use when asked to orchestrate agents, delegate a batch of tasks to OpenCode, start or resume an orchestration round, or check on running agents.
---

# Agent orchestrator

You are the **orchestrator**. You plan, write briefs, launch agents, watch them, review their work and integrate it. Agents do the implementation in their own git worktrees. Your own context and the user's budgets are the scarce resources; every rule below protects one of them.

`$S` below means this skill's `bin/` folder; use its absolute path. All scripts are bash (Git Bash on Windows) and read the project's settings from `<main checkout>/.orchestration/orchestrate.env`, found from any worktree.

If `reference/local.md` exists next to this file, read it before anything else: it holds this user's accounts, budget rules and model notes, and overrides the defaults here.

## Words used here

- **brief**: a file that fully describes one agent task. The agent gets a one-line message pointing to it, never the task text itself.
- **label**: a unique name per task (`[A-Za-z0-9._-]`). It names the worktree, the OpenCode session, the log and the progress file.
- **gate**: the project's full verification command (`GATE_CMD`), run only through `$S/gate.sh`. A task is green only when the gate says so.
- **ladder**: the order in which you spend models, cheapest first (below).
- **round**: one batch of related tasks, from preflight to integration.

## Start or resume a round

1. **Init.** `bash $S/init.sh` in the main checkout. It is idempotent: it creates `.orchestration/` (git-excluded) with `orchestrate.env`, `STATE.md`, `FINDINGS.md`, `briefs/_common.md` and `opencode-agent.jsonc`. Fill every empty value in `orchestrate.env`; ask the user for any you cannot find in the repo (the gate command above all). Done when `orchestrate.env` has no empty required value.
2. **Preflight.** `bash $S/preflight.sh`. Done when every `✗` line is fixed or reported to the user. If the free-model list changed, update `reference/local.md` or `FINDINGS.md`.
3. **Read state.** Read `.orchestration/STATE.md` and `.orchestration/FINDINGS.md`. On resume, `bash $S/status.sh` shows what is still running.
4. **Ask once.** One `AskUserQuestion` call covering what is not already recorded in `STATE.md`: the budget mode (free models only / free plus paid OpenCode / Codex and Claude allowed on request), any usage line to stop at, and permission to kill process trees of agents you launched. Write the answers into `STATE.md`. This single question up front replaces many mid-round interruptions.

## Plan the work

- Split the request into tasks small enough for one agent session: a few owned paths, a clear acceptance list, one branch. Tasks that touch the same files run one after another, never in parallel.
- Pick the lowest rung of the ladder that can do each task well. Design, schema, security and final review sit high; narrow, verifiable changes sit low.
- Write one brief per task from `templates/brief.md`, into `.orchestration/briefs/<label>.md`. A brief names the owned paths, a short source map (the files worth reading, so the agent does not explore the whole repo), acceptance cases, the gate, the risk, and stop conditions.
- Set the risk in the brief; it decides the review. **high**: money, auth or permissions, secrets, schema, data loss. **low**: a small change whose failure is visible and easily undone (text, styling, docs, an internal tool). **normal**: everything else. When unsure, take the higher one.
- Create each worktree yourself, from a freshly fetched base: `git fetch && git worktree add "$WORKTREES/<label>" -b <branch> origin/main`. Agents are not allowed to create, switch or remove worktrees.

## Launch

- Run `bash $S/launch.sh <label> <worktree> <provider/model> <brief>` as a background command (`run_in_background`), one call per agent. The launcher handles startup hangs (one retry), kills a run that finished but hangs on leftover background jobs, and writes `=== start` / `=== exit` lines to `.orchestration/logs/<label>.log`.
- **Measure, then scale.** Start one agent and read `bash $S/usage.sh` before and after it. Raise concurrency step by step only after the first run shows its real cost. Defaults: at most 2 paid and 3 free agents at once, and `GATE_SLOTS=1` on a laptop.
- Before every paid launch, read `usage.sh`. Stop launching paid agents at the line the user set.
- A follow-up to the same task (repair round, answers to its questions) goes to the same label, so it continues the same session with its cache. An independent review gets its own label and a fresh session.

## Watch

- Let the background launches notify you when they exit; use the `Monitor` tool for anything else you wait on. Check in at natural moments, not on a timer.
- At each check-in run `bash $S/status.sh`. Read its flags:
  - `HUNG?`: still running, log silent longer than `HUNG_IDLE`. Look at what the agent is waiting for (a background job, a browser, a server) before killing anything.
  - `BGJOB`: the last line is `waiting for N background job`. Legitimate while that job runs; a hang if the job itself is stuck.
  - `NOEXIT`: the launcher is gone without an `=== exit` line. Read the log tail and relaunch with `templates/resume.md` if work is unfinished.
  - `NOSTATUS`: exited 0 without a `STATUS` line. Treat it as unfinished: read the log tail and relaunch with `templates/resume.md`.
  - `NOCOMMIT`: says `DONE` but the run made no commit. Expected for research or a resumed run whose work was already committed; otherwise the work is missing or uncommitted.
  - `OUTSIDE`: during the run something changed outside the agent's worktree (another worktree, the main checkout, the orchestration config, its brief); the `=== outside change` lines in the log list what. Find out who changed it (the agent, another agent that ran meanwhile, or you), restore it, and hold that agent's work until you know.
- Run `bash $S/reap.sh` after killing a run and at every check-in; it removes orphaned headless browsers, disk-wide `find` runs and leftover dev servers.
- Kill only process trees you launched, and only with the permission recorded in step 4 of the start.

## Review and integrate

1. Every implementation gets a reviewer that is not its implementer. The brief's risk picks it:
   - **low**: you, reading the diff.
   - **normal**: another model, with `templates/review.md`.
   - **high**: a stronger rung, with `templates/review.md`. The reviewer proves the tests fail without the change and runs the gate with `--force`.

   After `REQUEST_CHANGES`, the second round checks only the open items and what changed since (`templates/review-round2.md`, same reviewer label). Still open after two rounds: ask the user.
2. Treat a `CHECK:` line as a claim. A task is green only when the gate run by the reviewer or by you is green on the exact head you integrate. `gate.sh` does not rerun content that already passed, so run your last one before integrating with `--force`.
3. Read the whole diff yourself before integrating. Look for scope creep (changes nobody asked for), tests that would still pass without the change, generated files that were edited by hand, secrets, and commit hygiene.
4. Integrate the way the repo's own rules say (its `AGENTS.md` / `CLAUDE.md`): branches, PRs, merge style, commit trailers. When an agent's commit needs a fix, fix it in that commit and keep history clean.
5. Copy the agent's `## Leftovers` and `## Ideas` from its progress file into `STATE.md`. Turn each leftover into a task or drop it with a reason.
6. Remove merged worktrees and branches you created, and record the outcome in `STATE.md`.

## Escalation ladder

1. **Free OpenCode models**: narrow, well-specified work behind a strict gate and a reviewer.
2. **Paid OpenCode models**: the main implementation rung. Cheapest model that does the job first; expensive models only for a deliberate one-off.
3. **Codex**: hard reviews, root-cause investigations, research, a second design opinion.
4. **Claude subagent**: security or auth review, the final review of a risky change, work the cheaper rungs failed twice.

Rungs 3 and 4 spend the user's other subscriptions, which have limits you cannot read. Before each use, ask the user with `AskUserQuestion`: what the task is, why a lower rung is not enough, its rough size, and the cheaper alternative. Skip the question only when the user approved that use in this session. When you need a decision rather than work done, ask a short advisor question first (`templates/advisor.md`); it costs far less than handing over the task. When and how, and how to call each rung: [reference/escalation.md](reference/escalation.md).

## Hard limits

- The agent message is the launcher's fixed one-liner. Every task detail lives in the brief file, because long messages and `<` `>` characters on the command line hang OpenCode on Windows.
- Agents commit locally in their own worktree. Pushing, merging, opening PRs, touching `main`, and creating or removing worktrees stay with you; the permission config denies them to agents.
- Long commands run in the foreground under `timeout`; agents leave no background jobs behind (`templates/common.md` says this to them).
- One label, one launcher. Wait for its `=== exit` before launching it again.
- Edit the skill's scripts only between rounds; the launcher runs from a temporary copy, but the others do not.
- On a limit error (`usage limit reached`, `Free usage limit reached`), stop using that model until its reset. Change the plan, never the route, account or session id, to get around a limit.
- Secrets stay out of agent environments: `UNSET_ENV_PREFIXES` strips them, and the permission config denies reading `.env` files.

## Keep state outside your context

- After every launch, finish, review and integration, update `STATE.md` (what runs where, decisions, open questions for the user). A fresh session must be able to resume from `STATE.md` and `FINDINGS.md` alone.
- Every new gotcha goes into `FINDINGS.md` with the date, what was observed and the fix. Check [reference/lessons.md](reference/lessons.md) first: most failures already have a known guard.
- Read logs with `tail` and `grep`, never whole. Around 150k tokens of context, at the next natural boundary (a task integrated, all agents running), update the state files and tell the user to `/clear` and resume with "read .orchestration/STATE.md and continue".

## References

- [reference/opencode.md](reference/opencode.md): OpenCode CLI behaviour, sessions, config keys, permission format, error messages, the usage API. Read before changing the launcher or the permission config, or when an error message is unfamiliar.
- [reference/escalation.md](reference/escalation.md): calling Codex and Claude subagents, and the ask-first template.
- [reference/lessons.md](reference/lessons.md): failures seen in real rounds and the guard for each.
