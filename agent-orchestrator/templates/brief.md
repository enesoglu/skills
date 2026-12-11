# Brief: <label>

Branch: `<branch>` in worktree `<worktree path>`, based on `<base sha>`.
Progress file: `<ORCH_DIR>/progress/<label>.md`.
Risk: <low | normal | high>

## Goal

<What must be true when you are done, in two to four sentences. Say why, if it helps choices.>

## Source map

Read these first; read anything else only when one of them points to it (at most ~<N> files in total):

- `<path>`: <why it matters>
- `<path>`: <why it matters>

## Owned paths

You may edit only:

- `<path or glob>`
- tests beside the files above

## Acceptance

Each item is shown by a test or by recorded command output:

1. <observable behaviour>
2. <edge case>
3. <failure path>

## Out of scope

- <tempting change that belongs to another task>

## Commits

<Planned commit series, or "one commit".>

## Stop conditions

- The gate is green on your final commit and every acceptance item is covered: `STATUS: DONE`.
- A question blocks the remaining work: `STATUS: BLOCKED` with the question in your progress file.
- The same failure survives three honest attempts: `STATUS: FAILED` with what you tried.
