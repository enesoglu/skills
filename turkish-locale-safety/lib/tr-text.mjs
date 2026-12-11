// Turkish-safe text helpers (JavaScript / TypeScript).
// Copy into a project as one module and route every Turkish-text operation through it.
// Machine text (ids, enum names, keys, protocol tokens) should NOT go through these:
// plain toLowerCase()/toUpperCase() are locale-independent in JS and right for that.

const TR = 'tr-TR';

/** Turkish lowercase: I -> ı, İ -> i. NFC first so "İ" (decomposed İ) behaves. */
export function trLower(s) {
  return s.normalize('NFC').toLocaleLowerCase(TR);
}

/** Turkish uppercase: i -> İ, ı -> I. */
export function trUpper(s) {
  return s.normalize('NFC').toLocaleUpperCase(TR);
}

/** "işte ılık" -> "İşte Ilık". Splits on whitespace only; keeps the rest of each word as typed. */
export function trCapitalizeWords(s) {
  return s
    .normalize('NFC')
    .split(/(\s+)/)
    .map((w) => (w.trim() ? trUpper(w.slice(0, 1)) + w.slice(1) : w))
    .join('');
}

const CIRCUMFLEX = { 'â': 'a', 'î': 'i', 'û': 'u' };
const ASCII_FOLD = { 'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u' };
const APOSTROPHES = /[’‘ʼ`´]/g; // ’ ‘ ʼ ` ´ -> '

/**
 * One normalization for comparing what a person typed with a stored value.
 * Use the SAME function at import time and at match time.
 *
 * options.foldCircumflex (default true): kâr == kar, hâlâ == hala.
 * options.asciiFold (default false): çay == cay, ılık == ilik. Only for loose search,
 *   never for answer checking where ç/c or ı/i change the word.
 */
export function normalizeForMatch(s, { foldCircumflex = true, asciiFold = false } = {}) {
  let out = trLower(s).replace(APOSTROPHES, "'").replace(/\s+/g, ' ').trim();
  if (foldCircumflex) out = out.replace(/[âîû]/g, (c) => CIRCUMFLEX[c]);
  if (asciiFold) out = out.replace(/[çğıöşü]/g, (c) => ASCII_FOLD[c]);
  return out;
}

/** URL slug: "İstanbul'da Çay Saati" -> "istanbulda-cay-saati". */
export function trSlug(s) {
  return normalizeForMatch(s, { foldCircumflex: true, asciiFold: true })
    .replace(/'/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

const collator = new Intl.Collator(TR);
/** Turkish alphabetical order: a b c ç d ... g ğ h ı i ... o ö p ... s ş t u ü v y z */
export const trCompare = collator.compare;

/** Case-insensitive Turkish equality (IRMAK == ırmak, IRMAK != irmak). */
export function trEqualsIgnoreCase(a, b) {
  return trLower(a) === trLower(b);
}

/** Letters, including Turkish ones. \w in JS is ASCII-only even with the u flag. */
export const TR_WORD = /\p{L}+/gu;

/** True if this runtime has the Turkish case rules (Node built without full ICU does not). */
export function hasTurkishIcu() {
  return 'i'.toLocaleUpperCase(TR) === 'İ' && 'I'.toLocaleLowerCase(TR) === 'ı';
}
