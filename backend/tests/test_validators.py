import unittest
from datetime import date, datetime

from app.core import validators as v


class PonTests(unittest.TestCase):
    def test_valid(self):
        self.assertEqual(v.parse_pon_id("2-10"), ("2-10", None))
        self.assertEqual(v.parse_pon_id("2-10/3-15"), ("2-10/3-15", None))

    def test_comma_is_converted(self):
        value, issue = v.parse_pon_id("6,11")
        self.assertEqual(value, "6-11")
        self.assertEqual(issue.level, "info")

    def test_ambiguous_and_plain_numbers_are_flagged(self):
        for raw in ("2,4-3,15", 3121, "abc"):
            value, issue = v.parse_pon_id(raw)
            self.assertIsNone(value)
            self.assertEqual(issue.code, "pon_invalid")

    def test_blank_is_ok(self):
        self.assertEqual(v.parse_pon_id(None), (None, None))


class PlanTests(unittest.TestCase):
    def test_values(self):
        self.assertEqual(v.parse_plan(1061.0), (1061, None))
        self.assertEqual(v.parse_plan("499"), (499, None))
        self.assertEqual(v.parse_plan(999999), (999999, None))
        self.assertEqual(v.parse_plan(None), (None, None))

    def test_invalid(self):
        for raw in (1_000_000, -5, "abc", 12.5, True):
            value, issue = v.parse_plan(raw)
            self.assertIsNone(value)
            self.assertEqual(issue.code, "plan_invalid")


class StatusTests(unittest.TestCase):
    def test_values(self):
        self.assertEqual(v.parse_status("Active")[0], "Active")
        self.assertEqual(v.parse_status("DeActive")[0], "DeActive")
        self.assertEqual(v.parse_status("de-active")[0], "DeActive")

    def test_blank_warns(self):
        value, issue = v.parse_status(None)
        self.assertIsNone(value)
        self.assertEqual(issue.code, "status_missing")

    def test_unknown(self):
        self.assertEqual(v.parse_status("pending")[1].code, "status_invalid")


class DateTests(unittest.TestCase):
    TODAY = date(2026, 11, 9)

    def test_text_dates_are_month_first(self):
        for raw, expected in (("11-14-24", date(2024, 11, 14)), ("12/15/24", date(2024, 12, 15)),
                              ("12-17-2024", date(2024, 12, 17)), ("2025-01-22", date(2025, 1, 22))):
            d, issues, sug = v.parse_install_date(raw, self.TODAY)
            self.assertEqual(d, expected)
            self.assertEqual(issues, [])
            self.assertIsNone(sug)

    def test_real_date_with_small_day_is_flagged_with_swap(self):
        d, issues, sug = v.parse_install_date(datetime(2024, 4, 11), self.TODAY)
        self.assertEqual(d, date(2024, 4, 11))
        self.assertEqual(sug, date(2024, 11, 4))
        self.assertEqual(issues[0].code, "date_maybe_swapped")

    def test_real_date_with_large_day_is_not_flagged(self):
        d, issues, sug = v.parse_install_date(datetime(2024, 11, 14), self.TODAY)
        self.assertEqual(issues, [])
        self.assertIsNone(sug)

    def test_same_day_and_month_not_flagged(self):
        self.assertEqual(v.parse_install_date(datetime(2024, 5, 5), self.TODAY)[1], [])

    def test_blank_and_garbage(self):
        self.assertEqual(v.parse_install_date(None, self.TODAY)[1][0].code, "install_date_missing")
        self.assertEqual(v.parse_install_date("soon", self.TODAY)[1][0].code, "date_invalid")
        self.assertEqual(v.parse_install_date("01-01-1999", self.TODAY)[1][0].code, "date_out_of_range")


class MiscTests(unittest.TestCase):
    def test_mobile(self):
        self.assertEqual(v.normalize_mobile(9876543210), ("9876543210", None))
        self.assertEqual(v.normalize_mobile("+91 98765 43210")[0], "9876543210")
        self.assertEqual(v.normalize_mobile("12345")[1].code, "mobile_invalid")
        self.assertEqual(v.normalize_mobile(None), (None, None))

    def test_email_optional(self):
        self.assertEqual(v.parse_email(None), (None, None))
        self.assertEqual(v.parse_email("a@b.co"), ("a@b.co", None))
        self.assertEqual(v.parse_email("nope")[1].code, "email_invalid")

    def test_geo(self):
        self.assertEqual(v.parse_geo("10.36, 77.98")[:2], (10.36, 77.98))
        self.assertEqual(v.parse_geo(None), (None, None, None))
        self.assertEqual(v.parse_geo("999, 999")[2].code, "geo_invalid")


if __name__ == "__main__":
    unittest.main()
