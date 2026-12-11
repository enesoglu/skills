"""Run: python -m unittest discover -s tests   (Python 3.8+, no dependencies)

Part 1 pins down how Python behaves, so the pitfalls in reference/ stay true.
Part 2 checks lib/tr_text.py against the same fixtures the JS tests use.
"""
import json
import re
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "lib"))
from tr_text import (  # noqa: E402
    normalize_for_match, tr_capitalize_words, tr_equals_ignore_case, tr_lower,
    tr_slug, tr_sort_key, tr_upper,
)

FX = json.loads((HERE / "fixtures.json").read_text(encoding="utf-8"))


class PlatformTraps(unittest.TestCase):
    def test_str_methods_ignore_turkish(self):
        self.assertEqual("I".lower(), "i")
        self.assertEqual("i".upper(), "I")
        self.assertEqual("İ".lower(), "i̇")
        self.assertEqual("İ".casefold(), "i̇")
        self.assertFalse("İSTANBUL".lower() == "istanbul")
        self.assertEqual("işi".title(), "Işi")

    def test_sorted_is_code_point_order(self):
        self.assertEqual(sorted(["zeytin", "çay", "ışık", "armut"]), ["armut", "zeytin", "çay", "ışık"])

    def test_re_ignorecase_folds_all_four_i(self):
        # Opposite of JavaScript: Python folds i, ı, I and İ together under re.I.
        for a, b in [("i", "İ"), ("ı", "I"), ("i", "ı")]:
            self.assertTrue(re.fullmatch(a, b, re.I), (a, b))

    def test_word_class_is_unicode(self):
        self.assertTrue(re.fullmatch(r"\w+", "şeker"))


class Helpers(unittest.TestCase):
    def test_lower(self):
        for i, o in FX["lower"]:
            self.assertEqual(tr_lower(i), o, i)

    def test_upper(self):
        for i, o in FX["upper"]:
            self.assertEqual(tr_upper(i), o, i)

    def test_capitalize(self):
        for i, o in FX["capitalize"]:
            self.assertEqual(tr_capitalize_words(i), o)

    def test_match_strict(self):
        for a, b in FX["match_strict"]:
            self.assertEqual(normalize_for_match(a), normalize_for_match(b), (a, b))
        for a, b in FX["match_strict_not_equal"]:
            self.assertNotEqual(normalize_for_match(a), normalize_for_match(b), (a, b))

    def test_match_loose(self):
        for a, b in FX["match_loose"]:
            self.assertEqual(normalize_for_match(a, ascii_fold=True), b)

    def test_idempotent(self):
        for a, _ in FX["match_strict"] + FX["lower"]:
            once = normalize_for_match(a)
            self.assertEqual(normalize_for_match(once), once)

    def test_slug(self):
        for i, o in FX["slug"]:
            self.assertEqual(tr_slug(i), o)

    def test_sort_matches_icu_order(self):
        self.assertEqual(sorted(FX["words_shuffled"], key=tr_sort_key), FX["words_tr_order"])

    def test_equals_ignore_case(self):
        self.assertTrue(tr_equals_ignore_case("IRMAK", "ırmak"))
        self.assertFalse(tr_equals_ignore_case("IRMAK", "irmak"))


if __name__ == "__main__":
    unittest.main()
