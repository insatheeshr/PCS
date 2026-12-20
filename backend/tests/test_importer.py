import io
import unittest
from datetime import date, datetime

from openpyxl import Workbook

from app.core import importer

HEADER = ["Inst_date", "cust_name", "nick_name", "user_id", "password", "plan", "pon_id",
          "mob_numb", "email", "address", "mac", "device_owned_by", "status", "geo_location"]


def make_book(rows, header=HEADER):
    wb = Workbook()
    ws = wb.active
    ws.append(header)
    for r in rows:
        ws.append(r)
    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)
    return buf


TODAY = date(2026, 11, 9)


class ImporterTests(unittest.TestCase):
    def test_clean_row(self):
        book = make_book([["11-14-24", "Test One", "nick", "UID_1", "pw1", 499, "2-10", 9876543210,
                           "t@example.com", "Some street", "GPON1", "PCS", "Active", None]])
        (row,) = importer.parse_workbook(book, today=TODAY)
        self.assertTrue(row.importable)
        self.assertEqual(row.issues, [])
        self.assertEqual(row.data["install_date"], date(2024, 11, 14))
        self.assertTrue(row.data["installation_status"])
        self.assertEqual(row.data["mobile"], "9876543210")
        self.assertEqual(row.data["plan"], 499)

    def test_missing_optional_and_status_warning(self):
        book = make_book([[datetime(2024, 11, 20), "Test Two", None, "UID_2", "pw", None, "6,11",
                           None, None, None, "GPON2", None, None, None]])
        (row,) = importer.parse_workbook(book, today=TODAY)
        codes = {i.code for i in row.issues}
        self.assertIn("status_missing", codes)
        self.assertIn("pon_converted", codes)
        self.assertNotIn("email_invalid", codes)
        self.assertTrue(row.importable)
        self.assertEqual(row.data["pon_id"], "6-11")

    def test_swapped_date_flag_and_apply(self):
        rows = [[datetime(2024, 4, 11), "A", None, "UID_3", "p", None, None, None, None, None, "M", None, "Active", None]]
        (flagged,) = importer.parse_workbook(make_book(rows), today=TODAY)
        self.assertEqual(flagged.data["install_date"], date(2024, 4, 11))
        self.assertIn("date_maybe_swapped", {i.code for i in flagged.issues})
        (applied,) = importer.parse_workbook(make_book(rows), swap_ambiguous_dates=True, today=TODAY)
        self.assertEqual(applied.data["install_date"], date(2024, 11, 4))
        self.assertNotIn("date_maybe_swapped", {i.code for i in applied.issues})

    def test_no_install_date_means_pending(self):
        book = make_book([[None, "B", None, "UID_4", "p", None, None, None, None, None, "M", None, "Active", None]])
        (row,) = importer.parse_workbook(book, today=TODAY)
        self.assertFalse(row.data["installation_status"])

    def test_missing_name_and_duplicates(self):
        book = make_book([
            ["11-14-24", None, None, "UID_5", "p", None, None, 9876543210, None, None, "M", None, "Active", None],
            ["11-14-24", "C", None, "UID_6", "p", None, None, 9876543210, None, None, "M", None, "Active", None],
            ["11-14-24", "D", None, "uid_6", "p", None, None, 9123456789, None, None, "M", None, "Active", None],
        ])
        r1, r2, r3 = importer.parse_workbook(book, today=TODAY)
        self.assertFalse(r1.importable)
        self.assertIn("duplicate_mobile", {i.code for i in r2.issues})
        self.assertFalse(r3.importable)
        s = importer.summarize([r1, r2, r3])
        self.assertEqual((s["total_rows"], s["importable"], s["skipped"]), (3, 1, 2))

    def test_blank_rows_skipped_and_header_aliases(self):
        header = ["Installation Date", "Name", "Code", "UserId", "Password", "Plan", "PON ID",
                  "Mobile Number", "Email", "Address", "Mac Address", "Modem Owned By", "Status"]
        book = make_book([[None] * 13,
                          ["2025-01-22", "E", "nickE", "UID_7", "p", 399, "2-10", None, None, None, "M", "RENT", "DeActive"]],
                         header=header)
        rows = importer.parse_workbook(book, today=TODAY)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0].data["nickname"], "nickE")
        self.assertEqual(rows[0].data["status"], "DeActive")

    def test_missing_required_column(self):
        with self.assertRaises(importer.ImportFormatError):
            importer.parse_workbook(make_book([], header=["cust_name", "plan"]))


if __name__ == "__main__":
    unittest.main()
