# Turkish text pitfalls, by platform

Every row marked **tested** is asserted in `tests/` (Node 22, Python 3.13, OpenJDK, PostgreSQL 16 with ICU). Rows marked **observed** were seen once but are not asserted; rows marked **docs** come from the platform's documentation and were not run.

## The four letters

| Upper | Lower | Note |
|---|---|---|
| `I` U+0049 | `ı` U+0131 | dotless pair |
| `İ` U+0130 | `i` U+0069 | dotted pair |

Language-neutral rules map `I ↔ i`, so they are wrong for Turkish in both directions, and they turn `İ` into `i` + U+0307 (two code points), which breaks equality, `length`, `includes` and indexes. Turkish also has `ç ğ ö ş ü` and circumflex vowels `â î û` (kâğıt, hâlâ, kâr).

## Two kinds of text

Before fixing a call, decide which kind of text it handles:

- **Machine text**: identifiers, enum names, JSON keys, config keys, HTTP headers, file extensions, SQL keywords, protocol tokens. It must give the same result on every machine. Use the language-neutral (root/invariant) form.
- **Human Turkish text**: names, words, answers, search input, labels. Use explicit Turkish rules (`tr-TR`).

Most bugs are one kind of text handled with the other kind's tool. JS and Python get machine text right by default and Turkish wrong. Java and .NET get it the other way round on a Turkish machine.

## JavaScript / TypeScript

| Code | Result | |
|---|---|---|
| `'I'.toLowerCase()` | `'i'` (should be `ı`) | tested |
| `'İ'.toLowerCase()` | `'i̇'`, length 2 | tested |
| `'İstanbul'.toLowerCase().includes('istanbul')` | `false` | tested |
| `'i'.toLocaleUpperCase('tr-TR')` | `'İ'` | tested |
| `'i'.toLocaleUpperCase()` (no argument) | depends on engine and host; never rely on it | observed |
| `[...].sort()` | UTF-16 order: `ç ğ ı ö ş ü` after `z` | tested |
| `Intl.Collator('en')` | `ilaç` before `ışık` (wrong) | tested |
| `Intl.Collator('tr')` | Turkish order | tested |
| `Intl.Collator('tr', {sensitivity:'base'})` | `kâr = kar`, `IRMAK = ırmak`, but `çay ≠ cay`, `ılık ≠ ilik` | tested |
| `/i/i.test('İ')`, also with `u` | `false` | tested |
| `/^\w+$/u.test('şeker')` | `false`: `\w` is ASCII-only even with `u`; use `\p{L}` | tested |
| `/\bay\b/.test('çay')` | `true`: `\b` treats `ç` as a non-word character | tested |
| `parseFloat('3,14')` | `3` (Turkish decimal comma) | tested |
| Node built without full ICU | `toLocale*Case('tr-TR')` silently wrong | check with `hasTurkishIcu()` |

Plain `toLowerCase()` is the right tool for machine text in JS: it never looks at the locale.

## Python

| Code | Result | |
|---|---|---|
| `'I'.lower()` | `'i'` | tested |
| `'İ'.lower()`, `'İ'.casefold()` | `'i̇'` | tested |
| `'işi'.title()` | `'Işi'` (should be `İşi`) | tested |
| `sorted(words)` | code point order | tested |
| `re.I` | folds `i ı I İ` together (unlike JS) | tested |
| `\w` | Unicode letters, includes Turkish | tested |
| `locale.strxfrm` | needs `tr_TR.UTF-8` installed on the OS; often missing in containers | tested (missing here) |

`str` case methods never read the locale, so no setting fixes them. Use the mapping in `lib/tr_text.py`, or PyICU if the project already has it.

## Java / Kotlin (JVM)

| Code (default locale `tr-TR`) | Result | |
|---|---|---|
| `"TITLE".toLowerCase()` | `"tıtle"` | tested |
| `"id".toUpperCase().equals("ID")` | `false` | tested |
| `Mode.valueOf("title".toUpperCase())` | `IllegalArgumentException` | tested |
| `String.format("%.2f", 3.14)` | `"3,14"`: breaks CSV, SQL, JSON written by hand | tested |
| `"ı".equalsIgnoreCase("i")` | `true`: folds all four i's | tested |
| `Collections.sort` | code point order | tested |
| `Collator.getInstance(tr)` | Turkish order | tested |

Fix: `toLowerCase(Locale.ROOT)` and `String.format(Locale.ROOT, ...)` for machine text, `Locale.forLanguageTag("tr-TR")` for Turkish text. Tests pass on an `en_US` CI and fail on a Turkish laptop, so run them once with `-Duser.language=tr -Duser.country=TR`. Kotlin's `lowercase()`/`uppercase()` use the invariant locale (docs); the deprecated `toLowerCase()` uses the default one.

## C# / .NET (docs, not run)

- `ToUpper()`, `ToLower()`, `string.Compare(a, b)`, `StartsWith(string)` use `CurrentCulture`, so the same trap as Java applies on a `tr-TR` machine.
- Machine text: `ToUpperInvariant()`, `StringComparison.Ordinal` or `OrdinalIgnoreCase`.
- Turkish text: `ToUpper(new CultureInfo("tr-TR"))`, `string.Compare(a, b, new CultureInfo("tr-TR"), CompareOptions.IgnoreCase)`.
- Analyzers CA1304, CA1305, CA1309 and CA1311 flag culture-sensitive calls; enable them.

## Dart / Flutter (from project experience, not run)

`toLowerCase()`/`toUpperCase()` take no locale and do not apply Turkish rules. Map `İ`/`I` by hand before lowercasing, as `lib/tr_text.py` does. For a forgiving search box, fold all four i's to `i` after lowercasing so "agile" finds "AĞILE" and the other way round, and say in a comment that this is on purpose.

## PostgreSQL

| SQL | Result | |
|---|---|---|
| `lower('IRMAK' COLLATE "tr-TR-x-icu")` | `ırmak` | tested |
| `lower(x)` with no `COLLATE` | uses the column or database collation; on a `C`/`en_US` database `I → i` | tested |
| `ORDER BY w COLLATE "C"` | Turkish letters after `z` | tested |
| `ORDER BY w COLLATE "tr-TR-x-icu"` | Turkish order | tested |
| `word ILIKE 'i%'` under a non-Turkish collation | also matches `Ilık` | tested |
| ICU `tr-TR-u-ks-level2`, `deterministic = false` | `IRMAK = ırmak`, `IRMAK ≠ irmak` | tested |
| ICU `tr-TR-u-ks-level1`, `deterministic = false` | also `kâr = KAR`, still `çay ≠ cay` | tested |
| `LIKE` on a nondeterministic collation | error before PostgreSQL 18 | tested on 16 |
| Generated column `lower(word COLLATE "tr-TR-x-icu")` + `text_pattern_ops` index | indexable Turkish prefix search | tested |

Notes:
- Set the collation where the data lives, not in each query: `word text COLLATE "tr-TR-x-icu"`, or for a new database `CREATE DATABASE app LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR' TEMPLATE template0` (PostgreSQL 15+).
- Official Docker images ship ICU; minimal or custom builds may not. Check `SELECT collname FROM pg_collation WHERE collname LIKE 'tr%'`.
- An ICU upgrade can change sort order. PostgreSQL then warns about a collation version mismatch; reindex the affected indexes and run `ALTER COLLATION ... REFRESH VERSION`.
- Sort in the database. Sorting a page of results in JS with `sort()` brings the bug back.

## Unicode normalization

Text from macOS file names, some keyboards and copy-paste can arrive decomposed (NFD): `ş` as `s` + U+0327. It looks the same and compares unequal (tested). Normalize to NFC at the boundary, before any compare, hash, slug or database write.

## Apostrophes

Proper-noun suffixes take an apostrophe (İstanbul'da), and phones type `’` U+2019. Map `’ ‘ ʼ` to `'` before matching.
