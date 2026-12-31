"""Read a customer Excel sheet and apply the agreed field rules. No database access here."""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from datetime import date
from typing import Any, BinaryIO, Optional, Union

from openpyxl import load_workbook

from . import validators as v

# Normalised header text -> app field. Headers are matched ignoring case, spaces and underscores.
HEADER_ALIASES = {
    "instdate": "install_date", "installationdate": "install_date", "installdate": "install_date",
    "custname": "name", "customername": "name", "name": "name",
    "nickname": "nickname", "code": "nickname",
    "userid": "isp_user_id", "username": "isp_user_id",
    "password": "password",
    "plan": "plan",
    "plantype": "plan_type",
    "activationdate": "activation_date", "activationtime": "activation_date",
    "expirydate": "expiry_date", "expirationdate": "expiry_date", "expirationtime": "expiry_date",
    "ponid": "pon_id", "onuid": "pon_id",
    "mobnumb": "mobile", "mobilenumber": "mobile", "mobile": "mobile",
    "email": "email",
    "address": "address",
    "mac": "mac", "macaddress": "mac",
    "deviceownedby": "device_owned_by", "modemownedby": "device_owned_by",
    "status": "status",
    "geolocation": "geo_location", "location": "geo_location",
}
REQUIRED_FIELDS = ("name", "isp_user_id")


class ImportFormatError(ValueError):
    pass


@dataclass
class ParsedRow:
    row_number: int
    data: dict[str, Any]
    issues: list[v.Issue] = field(default_factory=list)

    @property
    def importable(self) -> bool:
        return not any(i.level == "error" for i in self.issues)


def _norm_header(text: Any) -> str:
    return re.sub(r"[\s_\-]", "", str(text or "")).lower()


def _map_headers(header_row: tuple) -> dict[int, str]:
    mapping: dict[int, str] = {}
    for idx, cell in enumerate(header_row):
        target = HEADER_ALIASES.get(_norm_header(cell))
        if target and target not in mapping.values():
            mapping[idx] = target
    missing = [f for f in REQUIRED_FIELDS if f not in mapping.values()]
    if missing:
        raise ImportFormatError("Missing required column(s): " + ", ".join(missing))
    return mapping


def parse_workbook(
    source: Union[str, BinaryIO],
    swap_ambiguous_dates: bool = False,
    today: Optional[date] = None,
) -> list[ParsedRow]:
    wb = load_workbook(source, data_only=True, read_only=True)
    try:
        ws = wb.worksheets[0]
        rows_iter = ws.iter_rows(values_only=True)
        try:
            header = next(rows_iter)
        except StopIteration:
            raise ImportFormatError("The sheet is empty.")
        mapping = _map_headers(header)

        parsed: list[ParsedRow] = []
        seen_user_ids: set[str] = set()
        seen_mobiles: dict[str, int] = {}

        for offset, values in enumerate(rows_iter, start=2):
            raw = {mapping[i]: values[i] for i in mapping if i < len(values)}
            if all(v.clean_text(x) is None for x in raw.values()):
                continue
            row = _parse_row(offset, raw, swap_ambiguous_dates, today)
            uid = (row.data.get("isp_user_id") or "").lower()
            if uid:
                if uid in seen_user_ids:
                    row.issues.append(v.Issue("isp_user_id", "duplicate_user_id_in_file", "error",
                                              "This UserId already appears earlier in the file."))
                seen_user_ids.add(uid)
            mobile = row.data.get("mobile")
            if mobile:
                if mobile in seen_mobiles:
                    row.issues.append(v.Issue("mobile", "duplicate_mobile", "warning",
                                              f"Same mobile as row {seen_mobiles[mobile]}."))
                else:
                    seen_mobiles[mobile] = offset
            parsed.append(row)
        return parsed
    finally:
        wb.close()


def _parse_row(row_number: int, raw: dict, swap: bool, today: Optional[date]) -> ParsedRow:
    issues: list[v.Issue] = []
    data: dict[str, Any] = {
        "name": v.clean_text(raw.get("name")),
        "nickname": v.clean_text(raw.get("nickname")),
        "isp_user_id": v.clean_text(raw.get("isp_user_id")),
        "password": v.clean_text(raw.get("password")),
        "address": v.clean_text(raw.get("address")),
        "mac": v.clean_text(raw.get("mac")),
        "device_owned_by": v.clean_text(raw.get("device_owned_by")),
    }
    if not data["name"]:
        issues.append(v.Issue("name", "name_missing", "error", "Name is blank."))
    if not data["isp_user_id"]:
        issues.append(v.Issue("isp_user_id", "user_id_missing", "error", "UserId is blank."))

    for key, parser, name in (
        ("plan", v.parse_plan, "plan"),
        ("plan_type", v.parse_plan_type, "plan_type"),
        ("pon_id", v.parse_pon_id, "pon_id"),
        ("status", v.parse_status, "status"),
        ("mobile", v.normalize_mobile, "mobile"),
        ("email", v.parse_email, "email"),
        ("activation_date", lambda r: v.parse_plain_date(r, "activation_date", "Activation date"), "activation_date"),
        ("expiry_date", lambda r: v.parse_plain_date(r, "expiry_date", "Expiry date"), "expiry_date"),
    ):
        value, issue = parser(raw.get(key))
        data[name] = value
        if issue:
            issues.append(issue)

    install_date, date_issues, suggestion = v.parse_install_date(raw.get("install_date"), today)
    if swap and suggestion is not None:
        install_date = suggestion
        date_issues = [v.Issue("install_date", "date_swapped_applied", "info",
                               f"Day and month swapped to {suggestion.isoformat()}.")]
    data["install_date"] = install_date
    issues.extend(date_issues)
    # Customers that already have an installation date are imported as installed.
    data["installation_status"] = install_date is not None

    lat, lon, geo_issue = v.parse_geo(raw.get("geo_location"))
    data["latitude"], data["longitude"] = lat, lon
    if geo_issue:
        issues.append(geo_issue)
    return ParsedRow(row_number, data, issues)


def summarize(rows: list[ParsedRow]) -> dict:
    counts: dict[str, int] = {}
    for r in rows:
        for i in r.issues:
            counts[i.code] = counts.get(i.code, 0) + 1
    return {
        "total_rows": len(rows),
        "importable": sum(1 for r in rows if r.importable),
        "skipped": sum(1 for r in rows if not r.importable),
        "issue_counts": counts,
    }
