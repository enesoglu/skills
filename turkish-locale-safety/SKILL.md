---
name: "turkish-locale-safety"
description: "Find and fix Turkish text bugs in code: İ/ı case conversion, alphabetical sorting, search and answer matching, slugs, regex, decimal commas and PostgreSQL collation. Use when code lowercases, uppercases, sorts, compares, searches or slugifies text that can be Turkish, when an app targets Turkish users, or when something breaks only on a Turkish machine."
---

# Turkish Locale Safety

Turkish has two i's (`I/ı` and `İ/i`), so the default case rules of most languages are wrong for it, and code-point sorting puts `ç ğ ı ö ş ü` after `z`. These bugs pass every test written on an English machine. Use this skill to audit code that handles Turkish text, fix it with one shared set of helpers, and leave regression tests behind.

Read `reference/pitfalls.md` for the platform you are working in before changing code. It lists what each call actually returns, and most rows are backed by a test in `tests/`.

## 1. Sort the text into two kinds

For every string operation you touch, decide first:

- **Machine text** (ids, enum names, keys, headers, file extensions, SQL, protocol tokens): must behave the same everywhere. Use language-neutral rules: plain `toLowerCase()` in JS and Python, `Locale.ROOT` in Java, `*Invariant`/`Ordinal` in .NET.
- **Human Turkish text** (names, words, answers, search input, labels): use explicit `tr-TR` rules through the shared helpers.

Never fix a bug by switching machine text to Turkish rules or Turkish text to neutral rules. Say which kind each changed call handles in the summary.

## 2. Audit

Search the code for the calls that usually hide these bugs, then read each hit:

```bash
rg -n "toLowerCase|toUpperCase|toLocale(Lower|Upper)Case|localeCompare|\.sort\(|Intl\.Collator" --type-add 'web:*.{js,jsx,ts,tsx,mjs,vue,svelte}' -t web
rg -n "\.(lower|upper|casefold|title|capitalize)\(\)|sorted\(|\.sort\(|re\.I" -t py
rg -n "to(Lower|Upper)Case\(\)|equalsIgnoreCase|String\.format\(|Collections\.sort" -t java -t kotlin
rg -n "To(Upper|Lower)\(\)|string\.Compare\(|StartsWith\(|EndsWith\(" -t cs
rg -n -i "lower\(|upper\(|ilike|order by|collate" -g "*.sql" -g "*.ts" -g "*.py"
rg -n "\\\\w|\\\\b" -g "*.{js,ts,tsx}"
```

For each hit, note: which kind of text, what goes wrong with `IRMAK`, `İstanbul`, `çay`, `ılık`, and whether the same value is also normalized somewhere else (two normalizations that disagree are a common cause of "correct answer rejected").

## 3. Fix with one module

- Put the helpers in one module and route every Turkish-text operation through it. Start from `lib/tr-text.mjs` (JS/TS) or `lib/tr_text.py`; adapt names and style to the project.
- Keep a single `normalizeForMatch` and call the same function when data is imported and when a person's input is checked. Normalize to NFC at every boundary.
- Keep the alphabet in one place if the product shows letters (letter pickers, A–Z navigation). Derive everything else from it.
- Sort with Turkish collation where the data lives: `Intl.Collator('tr')` in JS, `tr_sort_key` in Python, `Collator.getInstance(tr)` in Java, `COLLATE "tr-TR-x-icu"` in SQL. Prefer sorting in the database.
- Replace `\w` with `\p{L}` (JS, `u` flag) and avoid `\b` next to Turkish letters.
- Write numbers for files, SQL and JSON with the neutral locale; show them to people with `tr-TR`.

## 4. PostgreSQL

- Give Turkish text columns `COLLATE "tr-TR-x-icu"` or create the database with the ICU `tr-TR` locale.
- For case-insensitive equality, a nondeterministic ICU collation: `tr-TR-u-ks-level2` (case only) or `tr-TR-u-ks-level1` (case and circumflex). It never merges `ç/c` or `ı/i`.
- `LIKE` does not work on nondeterministic collations before PostgreSQL 18. For prefix search, store a generated key `lower(col COLLATE "tr-TR-x-icu")` and index it with `text_pattern_ops`.
- `lower(col)` without `COLLATE` follows the database's collation, which is often `C` or `en_US`. Check it.

## 5. Leave tests behind

Copy the helper tests and `tests/fixtures.json` into the project and run them in CI. For JVM and .NET code, run the suite once with the default locale set to `tr-TR`; that is the machine where the bug appears. Add a fixture row for every bug you fix, using the input that broke.

## Decisions to ask about, not guess

- **How loose matching should be.** Folding circumflex (`kâr = kar`) is usually right. Folding `ç→c`, `ı→i` helps people on English keyboards in a search box but is wrong for checking answers, where `çam` and `cam` are different words. Ask which one the feature needs.
- **Whether `ı` and `i` should match in search.** Some products fold all four i's on purpose. If you do, say so in a comment.
- **Database migrations.** Changing a column's collation rewrites indexes. Propose it; don't run it on shared data without a yes.

## What to report

A short list: each bug found (file, line, the input that breaks it, what the user would see), the fix, which kind of text it is, and the tests added. Say which platforms you could run and which rows you took from documentation.
