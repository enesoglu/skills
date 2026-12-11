# turkish-locale-safety

A skill that teaches a coding agent to find and fix Turkish text bugs: `İ/ı` case conversion, alphabetical order, answer and search matching, slugs, regex, decimal commas and PostgreSQL collation.

It came out of a Turkish word game where these bugs actually shipped: the letter İ broke, the alphabet sorted `ç ğ ı ö ş ü` after `z`, and correct answers were rejected because two parts of the code normalized text differently.

## What's inside

| Path | What it is |
|---|---|
| `SKILL.md` | The workflow: sort text into machine vs Turkish, audit, fix with one module, PostgreSQL, tests |
| `reference/pitfalls.md` | What each call really returns in JS/TS, Python, Java/Kotlin, C#, Dart and PostgreSQL |
| `lib/tr-text.mjs`, `lib/tr_text.py` | Drop-in helpers: `trLower`, `trUpper`, `normalizeForMatch`, `trSlug`, Turkish sort |
| `tests/` | Runnable checks that back the reference and test the helpers |
| `evals/evals.json` | Prompts and expectations for measuring the skill with and without it loaded |

## Run the checks

```bash
node --test tests/turkish-locale.test.mjs          # Node 18+
python -m unittest discover -s tests               # Python 3.8+
java tests/TurkishLocaleCheck.java                 # JDK 11+
psql -v ON_ERROR_STOP=1 -f tests/turkish-locale.sql  # PostgreSQL 15+ with ICU
```

None of them need dependencies. The SQL check runs in a transaction and rolls back.

## Example

> Players say "IŞIK" is rejected when the answer is "ışık". The check is `answer.trim().toLowerCase() === expected.toLowerCase()`.

With the skill, the agent replaces both sides with one `normalizeForMatch` (Turkish lowercase, NFC, trim, circumflex folding), keeps `ç/c` and `ı/i` distinct because this is answer checking, and adds `IŞIK`/`ışık` to the regression fixtures.
