// Run: node --test tests/   (Node 18+, no dependencies)
// Part 1 pins down how the platform behaves, so the pitfalls in reference/ stay true.
// Part 2 checks the helpers in lib/. Copy part 2 (and the fixtures) into a project as its regression test.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  trLower, trUpper, trCapitalizeWords, normalizeForMatch, trSlug,
  trCompare, trEqualsIgnoreCase, TR_WORD, hasTurkishIcu,
} from '../lib/tr-text.mjs';

const fx = JSON.parse(readFileSync(new URL('./fixtures.json', import.meta.url)));

test('platform: runtime has Turkish ICU data', () => {
  assert.ok(hasTurkishIcu(), 'This Node has no full ICU; toLocale*Case("tr-TR") will be wrong');
});

test('platform trap: toLowerCase/toUpperCase ignore Turkish', () => {
  assert.equal('I'.toLowerCase(), 'i');
  assert.equal('i'.toUpperCase(), 'I');
  assert.equal('İ'.toLowerCase(), 'i̇'); // two characters
  assert.equal('İSTANBUL'.toLowerCase().length, 9);
  assert.equal('İstanbul'.toLowerCase().includes('istanbul'), false);
});

test('platform trap: default sort() puts Turkish letters after z', () => {
  assert.deepEqual(['zeytin', 'çay', 'ışık', 'armut'].sort(), ['armut', 'zeytin', 'çay', 'ışık']);
  assert.deepEqual(['ilaç', 'ışık'].sort(new Intl.Collator('en').compare), ['ilaç', 'ışık']);
  assert.deepEqual(['ilaç', 'ışık'].sort(new Intl.Collator('tr').compare), ['ışık', 'ilaç']);
});

test('platform trap: regex case-insensitivity and \\w, \\b', () => {
  assert.equal(/i/i.test('İ'), false);
  assert.equal(/i/iu.test('İ'), false);
  assert.equal(/^\w+$/u.test('şeker'), false);
  assert.equal(/\bay\b/.test('çay'), true); // \b sees ç as a non-word char
});

test('platform trap: NFD input does not equal NFC', () => {
  assert.notEqual('şeker', 'şeker');
  assert.equal('şeker'.normalize('NFC'), 'şeker');
});

test('platform trap: Turkish collation keeps ç/c and ı/i apart even at base sensitivity', () => {
  const base = new Intl.Collator('tr', { sensitivity: 'base' });
  assert.notEqual(base.compare('çay', 'cay'), 0);
  assert.notEqual(base.compare('ılık', 'ilik'), 0);
  assert.equal(base.compare('kâr', 'kar'), 0);
  assert.equal(base.compare('IRMAK', 'ırmak'), 0);
});

test('platform trap: number parsing ignores the Turkish decimal comma', () => {
  assert.equal(parseFloat('3,14'), 3);
  assert.equal((1234.5).toLocaleString('tr-TR'), '1.234,5');
});

test('trLower', () => { for (const [i, o] of fx.lower) assert.equal(trLower(i), o, i); });
test('trUpper', () => { for (const [i, o] of fx.upper) assert.equal(trUpper(i), o, i); });
test('trCapitalizeWords', () => { for (const [i, o] of fx.capitalize) assert.equal(trCapitalizeWords(i), o); });

test('normalizeForMatch strict', () => {
  for (const [a, b] of fx.match_strict) assert.equal(normalizeForMatch(a), normalizeForMatch(b), `${a} vs ${b}`);
  for (const [a, b] of fx.match_strict_not_equal) assert.notEqual(normalizeForMatch(a), normalizeForMatch(b), `${a} vs ${b}`);
});

test('normalizeForMatch loose (asciiFold)', () => {
  for (const [a, b] of fx.match_loose) assert.equal(normalizeForMatch(a, { asciiFold: true }), b);
});

test('normalizeForMatch is idempotent', () => {
  for (const [a] of [...fx.match_strict, ...fx.lower]) {
    const once = normalizeForMatch(a);
    assert.equal(normalizeForMatch(once), once);
  }
});

test('trSlug', () => { for (const [i, o] of fx.slug) assert.equal(trSlug(i), o); });

test('trCompare gives Turkish alphabetical order', () => {
  assert.deepEqual([...fx.words_shuffled].sort(trCompare), fx.words_tr_order);
});

test('trEqualsIgnoreCase', () => {
  assert.ok(trEqualsIgnoreCase('IRMAK', 'ırmak'));
  assert.ok(!trEqualsIgnoreCase('IRMAK', 'irmak'));
  assert.ok(trEqualsIgnoreCase('İNCE', 'ince'));
});

test('TR_WORD matches whole Turkish words', () => {
  assert.deepEqual('bir çay, iki şeker!'.match(TR_WORD), ['bir', 'çay', 'iki', 'şeker']);
});
