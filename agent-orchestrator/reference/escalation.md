# Escalation: Codex and Claude subagents

Rungs 3 and 4 of the ladder spend subscriptions whose remaining limits the orchestrator cannot read. Ask first, keep the work bounded, and log it like any other agent run.

## Ask first

Use one `AskUserQuestion` per escalation, unless the user already approved that use in this session (record approvals in `STATE.md`). Put the facts in the question itself, because the user may see only the dialog:

> Task `<label>`: <one line>. A lower rung is not enough because <reason>. Expected size: <files / minutes>. Use Codex for it?

Options, recommended first: `Use Codex` / `Use a Claude subagent` / `Stay on OpenCode (<model>)` / `Skip this task`.

## Advisor question

A decision needs an answer, not an agent run. Fill in `templates/advisor.md` (eight lines at most, no pasted logs or diffs), save it as `.orchestration/briefs/<label>-q<n>.md`, and send it to Codex or a Claude subagent on a model at least as strong as yours.

Ask one when:

- an architecture or approach decision is unclear and expensive to undo;
- the same failure survived three attempts;
- two reviews contradict each other;
- a `Risk: high` task is about to be integrated and a specific doubt remains.

Never ask to be reassured, or what the gate or a reviewer can answer. At most two per task and six per round; the second one on a task needs a new fact. The ask-first rule holds, but one approval may cover a round's advisor questions. Record the answer under `## Decisions` in `STATE.md`.

```bash
codex exec -C "<worktree>" -s read-only -o "$ORCH_DIR/logs/<label>-q<n>.last.md" \
  "Read the file <question file> and answer it." > "$ORCH_DIR/logs/<label>-q<n>.codex.txt" 2>&1
```

## Codex

Two ways in; prefer the plugin when it is installed.

- **Codex plugin for Claude Code** (`openai/codex-plugin-cc`): the `codex:codex-rescue` subagent takes a substantial task, an investigation or a second implementation pass; `/codex:review` and `/codex:adversarial-review` review the current changes. The user installs it with `/plugin marketplace add openai/codex-plugin-cc`, `/plugin install codex@openai-codex`, then `/codex:setup`.
- **Codex CLI directly**, for a brief-driven run that leaves a log like the OpenCode agents:

  ```bash
  codex exec -C "<worktree>" -s workspace-write -o "$ORCH_DIR/logs/<label>.last.md" \
    "Read the file <brief> and follow it exactly." > "$ORCH_DIR/logs/<label>.log" 2>&1
  ```

  Run it as a background command. `-o` writes the final message to its own file.

Good uses: adversarial review of a risky diff, root cause of a bug two agents could not fix, research with sources written to a file, a second opinion on a schema or API design.

## Claude subagent

Use the `Agent` tool. It runs on the same Claude plan as you, so it spends the user's Claude limit directly.

- Pick the model per task: the strongest model for security, auth and final review; a cheaper one for read-only searches.
- Give it the brief path and the exact question. Ask for findings in a file under `.orchestration/reviews/` and a short summary back, so its output does not flood your context.

Good uses: security or auth review, the final review of a large or risky change, a task where cheaper rungs failed twice.

## After any escalation

Record in `STATE.md` what was escalated, to which rung, and the result. When the user tells you about remaining limits ("Codex is at 80% this week"), record that too.
