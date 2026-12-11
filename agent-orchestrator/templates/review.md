# Review brief: <label>

Review branch `<branch>` (worktree `<worktree path>`) against `<base>`. The implementer's brief: `<brief path>`. You are not its author; judge it fresh.

Do not change code. Write your review to `<ORCH_DIR>/reviews/<label>.md`.

## Checks

1. **Gate.** Run `bash <SKILL_BIN>/gate.sh` on the branch head yourself (`--force` when the brief says `Risk: high`). Record the result and the sha.
2. **Acceptance.** For each acceptance item in the brief, name the test or output that shows it, or mark it missing.
3. **Scope.** List every change outside the owned paths or beyond the goal, user-facing ones first.
4. **Tests that test.** Read every new test for one that cannot fail (mocked away, loosened, deleted cases). For a bug fix or `Risk: high`, also prove it: for the main behaviour, revert only the production change (keep the tests), run those tests, and confirm they fail. Restore afterwards (`git checkout -- .`; after `git apply -R --3way` also `git reset -q`).
5. **Leftovers.** The implementer's `## Leftovers` is complete: callers, the same bug elsewhere, the counterpart, silent failures.
6. **Code.** Correctness, error paths, security, data handled per user, generated files changed only through their generator.
7. **History.** Each commit is one logical change, builds alone, follows the repo's message style and carries its trailer. No `wip` or `fixup!` commits left.

## Review file

```
VERDICT: APPROVE | REQUEST_CHANGES
GATE: green | red @ <sha>
REQUIRED:
- <file:line> <what must change and why>
OPTIONAL:
- <suggestion>
```

End your final message with the `STATUS` block from the shared rules (`STATUS: DONE` once the review file is written).
