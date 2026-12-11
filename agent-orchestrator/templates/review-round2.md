# Second review: <label>

You asked for changes on branch `<branch>`. The implementer answered with `<old sha>..<new sha>`. After a rebase, compare with `git range-diff <base> <old sha> <new sha>`.

Do not change code, and do not repeat the full review. Append to `<ORCH_DIR>/reviews/<label>.md`.

1. For each `REQUIRED` item of your first review: closed or still open, with the line or test that shows it.
2. Read what changed since your first review. Look only for problems that change introduced.
3. Run `bash <SKILL_BIN>/gate.sh` on the new head (`--force` when the brief says `Risk: high`).

End the review file with `VERDICT`, `GATE` and `REQUIRED` as in the first review, and your final message with the `STATUS` block from the shared rules.
