"""Turkish-safe text helpers (Python 3).

Python's str.lower()/upper()/casefold() ignore the locale and always use the
language-neutral rules, so they are right for machine text (ids, keys, enum
names) and wrong for Turkish words: "I".lower() == "i" and "İ".lower() is
"i" + U+0307 (two characters). Route every Turkish-text operation through here.
"""

from __future__ import annotations

import re
import unicodedata

__all__ = [
    "tr_lower", "tr_upper", "tr_capitalize_words", "normalize_for_match",
    "tr_slug", "tr_sort_key", "tr_equals_ignore_case", "TR_ALPHABET",
]


def _nfc(s: str) -> str:
    return unicodedata.normalize("NFC", s)


def tr_lower(s: str) -> str:
    """I -> ı, İ -> i, then the normal rules."""
    return _nfc(s).replace("I", "ı").replace("İ", "i").lower()


def tr_upper(s: str) -> str:
    """i -> İ, ı -> I (the latter is already what str.upper() does)."""
    return _nfc(s).replace("i", "İ").upper()


def tr_capitalize_words(s: str) -> str:
    """'işte ılık' -> 'İşte Ilık'. str.title() would give 'Işte Ilık'."""
    return "".join(
        tr_upper(w[:1]) + w[1:] if w.strip() else w
        for w in re.split(r"(\s+)", _nfc(s))
    )


_CIRCUMFLEX = str.maketrans({"â": "a", "î": "i", "û": "u"})
_ASCII_FOLD = str.maketrans({"ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u"})
_APOSTROPHES = re.compile("[’‘ʼ`´]")


def normalize_for_match(s: str, *, fold_circumflex: bool = True, ascii_fold: bool = False) -> str:
    """One normalization for comparing typed input with stored values.

    Use the SAME function at import time and at match time.
    fold_circumflex: kâr == kar, hâlâ == hala (default on).
    ascii_fold: çay == cay, ılık == ilik. Loose search only, never answer checking.
    """
    out = _APOSTROPHES.sub("'", tr_lower(s))
    out = re.sub(r"\s+", " ", out).strip()
    if fold_circumflex:
        out = out.translate(_CIRCUMFLEX)
    if ascii_fold:
        out = out.translate(_ASCII_FOLD)
    return out


def tr_slug(s: str) -> str:
    """"İstanbul'da Çay Saati" -> "istanbulda-cay-saati"."""
    out = normalize_for_match(s, ascii_fold=True).replace("'", "")
    return re.sub(r"[^a-z0-9]+", "-", out).strip("-")


# Same order as ICU's Turkish collation (Intl.Collator('tr'), Postgres "tr-TR-x-icu").
TR_ALPHABET = "abcçdefgğhıijklmnoöpqrsştuüvwxyz"
_RANK = {c: i for i, c in enumerate(TR_ALPHABET)}


def tr_sort_key(s: str):
    """sorted(words, key=tr_sort_key) gives Turkish alphabetical order with no OS locale.

    Primary: letters in TR_ALPHABET order (â/î/û count as a/i/u), digits first,
    anything else after the letters by code point. Ties: plain letter before
    circumflex, then lowercase before uppercase, matching ICU.
    """
    low = tr_lower(s)
    primary, secondary = [], []
    for ch in low:
        base = ch.translate(_CIRCUMFLEX)
        if base in _RANK:
            primary.append((1, _RANK[base]))
        elif base.isdigit():
            primary.append((0, ord(base)))
        else:
            primary.append((2, ord(base)))
        secondary.append(0 if base == ch else 1)
    tertiary = [1 if ch != tr_lower(ch) else 0 for ch in _nfc(s)]
    return (primary, secondary, tertiary)


def tr_equals_ignore_case(a: str, b: str) -> bool:
    """IRMAK == ırmak, IRMAK != irmak."""
    return tr_lower(a) == tr_lower(b)
