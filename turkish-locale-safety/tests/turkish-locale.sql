-- Run: psql -v ON_ERROR_STOP=1 -f tests/turkish-locale.sql   (PostgreSQL 15+ built with ICU)
-- Everything runs in one transaction and is rolled back. A failed check raises an error.
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;

CREATE FUNCTION pg_temp.check(name text, ok boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF ok IS NOT TRUE THEN RAISE EXCEPTION 'FAIL %', name; END IF;
  RAISE NOTICE 'ok   %', name;
END $$;

SELECT pg_temp.check('ICU Turkish collation exists',
  EXISTS (SELECT 1 FROM pg_collation WHERE collname = 'tr-TR-x-icu'));

-- Case conversion follows the collation of the expression.
SELECT pg_temp.check('fix: lower(... COLLATE tr) turns I into ı',
  lower('IRMAK' COLLATE "tr-TR-x-icu") = 'ırmak');
SELECT pg_temp.check('fix: upper(... COLLATE tr) turns i into İ',
  upper('istanbul' COLLATE "tr-TR-x-icu") = 'İSTANBUL');

CREATE TEMP TABLE w(word text) ON COMMIT DROP;
INSERT INTO w VALUES ('zeytin'),('çay'),('armut'),('ışık'),('ilaç'),('cam'),('şeker'),('üzüm'),('Ilık'),('İnce');

SELECT pg_temp.check('fix: ORDER BY ... COLLATE tr gives Turkish order',
  (SELECT string_agg(word, ',' ORDER BY word COLLATE "tr-TR-x-icu") FROM w)
  = 'armut,cam,çay,Ilık,ışık,ilaç,İnce,şeker,üzüm,zeytin');
SELECT pg_temp.check('trap: ORDER BY ... COLLATE "C" puts Turkish letters after z',
  (SELECT string_agg(word, ',' ORDER BY word COLLATE "C") FROM w)
  = 'Ilık,armut,cam,ilaç,zeytin,çay,üzüm,İnce,ışık,şeker');

-- Case-insensitive equality: a nondeterministic ICU collation.
CREATE COLLATION pg_temp.tr_ci (provider = icu, locale = 'tr-TR-u-ks-level2', deterministic = false);
CREATE COLLATION pg_temp.tr_ci_ai (provider = icu, locale = 'tr-TR-u-ks-level1', deterministic = false);
SELECT pg_temp.check('fix: tr_ci makes IRMAK = ırmak', 'IRMAK' = 'ırmak' COLLATE pg_temp.tr_ci);
SELECT pg_temp.check('fix: tr_ci keeps IRMAK <> irmak', 'IRMAK' <> 'irmak' COLLATE pg_temp.tr_ci);
SELECT pg_temp.check('fix: tr_ci_ai also folds circumflex (kâr = KAR)', 'kâr' = 'KAR' COLLATE pg_temp.tr_ci_ai);
SELECT pg_temp.check('fix: tr_ci_ai still keeps çay <> cay', 'çay' <> 'cay' COLLATE pg_temp.tr_ci_ai);

-- LIKE/ILIKE: nondeterministic collations reject LIKE before PostgreSQL 18,
-- so prefix search goes through a stored Turkish-lowered key instead.
CREATE TEMP TABLE t(
  word text,
  word_key text GENERATED ALWAYS AS (lower(word COLLATE "tr-TR-x-icu")) STORED
) ON COMMIT DROP;
CREATE INDEX ON t (word_key text_pattern_ops);
INSERT INTO t(word) VALUES ('Ilık'),('İnce'),('IRMAK'),('ilaç');
SELECT pg_temp.check('fix: generated key finds ı-words for prefix ı',
  (SELECT string_agg(word, ',' ORDER BY word) FROM t WHERE word_key LIKE 'ı%') = 'IRMAK,Ilık');
SELECT pg_temp.check('fix: generated key finds i-words for prefix i',
  (SELECT string_agg(word, ',' ORDER BY word COLLATE "C") FROM t WHERE word_key LIKE 'i%') = 'ilaç,İnce');
SELECT pg_temp.check('trap: ILIKE ''i%'' under a non-Turkish collation also matches Ilık',
  EXISTS (SELECT 1 FROM t WHERE word COLLATE "C" ILIKE 'i%' AND word = 'Ilık')
  OR EXISTS (SELECT 1 FROM t WHERE word COLLATE "en-US-x-icu" ILIKE 'i%' AND word = 'Ilık'));

ROLLBACK;
