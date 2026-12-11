# Lessons from real rounds

Each entry: what happened, why, and the guard that now prevents it. Read the matching entry before changing a rule; add new ones to the project's `FINDINGS.md`.

## Budget

- **A 5-hour allowance gone in 6 minutes.** Five agents launched at once on expensive models, each reading much of the repo. Guard: measure one agent first, cheapest model first, `usage.sh` before every paid launch, briefs with a source map.
- **~190k tokens per step.** A model advertising a 1M window never auto-compacted; full test output and whole files went into context. Guard: cap `limit.context` in the agent config, `gate.sh` prints only a summary, `common.md` rule on context economy.
- **Free models hit daily caps after two or three heavy runs**, and free models disappear without notice. Guard: preflight lists current models; on a cap, stop that model until the reset instead of hopping routes.

## Hangs

- **Runs that never start.** About 1 in 10 launches never created a session; `<` or `>` in the message hung it every time. Guard: the launcher sends only a fixed one-line message and retries once after `STARTUP_WATCH`.
- **Finished runs that never exit.** An agent printed `STATUS: DONE` but left a dev server in the background; the wrapper waited on it for hours. Guard: the launcher kills the tree once STATUS is printed, the log ends with `waiting for N background job`, and the log is idle for `DONE_IDLE`.
- **Agents waiting on their own background jobs.** An agent backgrounded a long script and ended its turn "waiting for the notification". OpenCode does resume the model when the job ends, so this is only a hang if the job hangs. Guard: `common.md` asks for foreground commands under `timeout`; `status.sh` flags `BGJOB` + `HUNG?` for you to inspect.
- **Hung runs went unnoticed for hours** because the watcher only reported exits. Guard: `status.sh` at every check-in compares log age with `HUNG_IDLE`.
- **Editing the launcher broke running agents** (bash reads scripts incrementally). Guard: the launcher re-executes itself from a temporary copy.

## Machine

- **Orphaned processes**: about 20 headless browsers from Playwright tests and a `find /` crawling the whole disk, left behind by killed runs. Guard: `reap.sh` after every gate and at check-ins; the permission config denies disk-wide `find`.
- **Parallel gates failed** on database connection limits, lint locks and timeouts when the machine was busy. Guard: `GATE_SLOTS` (1 on a laptop), `gate.sh` serialises.
- **Killing an agent tree needed the user's approval** in the middle of a round, because the Claude Code auto-mode classifier refuses it otherwise. Guard: ask for that permission once at the start of the round.

## Quality

- **False DONE.** A free model reported `CHECK: green` from a partial build; the work was a skeleton with failing tests. Guard: only a gate run by the reviewer or orchestrator counts.
- **Green on a commit that was never tested.** `gate.sh` printed `green @ <sha>` while the worktree held uncommitted changes. Guard: a passing run on a dirty worktree reports `NOT green` and exits 3.
- **Unrequested changes.** A cheap model also changed a user-facing limit it was not asked to touch. Guard: owned paths in the brief, `common.md` sends ideas to the progress file, the orchestrator reads every diff.
- **Tests that did not test.** Guard: the reviewer checks that new tests fail without the change (revert the production part, run the tests).
- **CI caught what the local gate missed** (an end-to-end suite outside `task check`, per-commit checks). Guard: make `GATE_CMD` match what CI runs.

## Repository

- **Agents worked on a stale base**: local `main` was many commits behind `origin/main`. Guard: preflight fetches and compares; worktrees start from `origin/main`.
- **Agents wrote outside their worktree.** Guard: the permission config allows edits only in the worktree and the orchestration folders, and denies external directories by default. Shell commands still run with the user's rights, so the launcher also snapshots the other worktrees, the main checkout, the orchestration config and the brief before each run and logs `=== outside change` lines afterwards (`status.sh` flag `OUTSIDE`). It detects; it does not prevent, and it does not see files outside the repository.
- **The Codex Windows sandbox does not contain OpenCode agents yet** (tried December 2026 with codex-cli 0.167 and OpenCode 2.3). `codex sandbox -P :workspace` blocks writes outside the workspace as promised, but the elevated mode runs as a separate sandbox account that cannot read the user's npm, OpenCode and Git installs, and in MXC mode OpenCode starts while its shell tool (Git Bash) fails to start. Real isolation on Windows still means WSL2, a container or a separate OS user.

## Network and providers

- **One network drop killed every agent at once.** Sessions keep their history. Guard: relaunch each label with `templates/resume.md`, staggered.
- **Provider outages** (CI not starting, module proxy errors) look like code failures. Guard: rerun once before debugging; note it in `FINDINGS.md`.
