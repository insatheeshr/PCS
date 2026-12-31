"""Renewal windows for prepaid services, and reading the provider's customer export (Airtel CSV)."""
from __future__ import annotations

import csv
import io
import re
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from typing import Any, Optional

from openpyxl import load_workbook

WINDOWS = ("expired", "today", "soon", "missing")


def window_bounds(window: str, today: date, days: int, grace: int):
    """Return (start, end) inclusive expiry-date bounds, or None for 'missing'."""
    if window == "expired":
        return today - timedelta(days=grace), today - timedelta(days=1)
    if window == "today":
        return today, today
    if window == "soon":
        return today + timedelta(days=1), today + timedelta(days=days)
    return None


# ---------------------------------------------------------------- provider export
_USER_COLS = ("username", "user", "userid", "ispuserid", "customerid")
_ACTIVATION_COLS = ("activationtime", "activationdate", "activatedon", "activation", "startdate")
_EXPIRY_COLS = ("expirationtime", "expirationdate", "expirydate", "expiry", "expiresOn".lower(),
                "expiredate", "enddate", "validtill", "renewaldate")
_PLAN_COLS = ("group", "plan", "planname", "package", "subplanname")
_NAME_COLS = ("name", "customername", "custname")


def _norm(text: Any) -> str:
    return re.sub(r"[^a-z0-9]", "", str(text or "").lower())


def parse_portal_date(raw: Any) -> Optional[date]:
    """Provider exports write the day first: 02/12/2026 00:00:00 is 2 December 2026."""
    if raw is None:
        return None
    if isinstance(raw, datetime):
        return raw.date()
    if isinstance(raw, date):
        return raw
    text = str(raw).strip()
    if not text:
        return None
    token = text.split()[0].replace(".", "/")
    for fmt in ("%d/%m/%Y", "%d-%m-%Y", "%Y-%m-%d", "%d/%m/%y", "%d-%b-%Y", "%d %b %Y"):
        try:
            return datetime.strptime(token if " " not in fmt else text[:11], fmt).date()
        except ValueError:
            continue
    return None


def plan_from_group(group: Optional[str]) -> tuple[Optional[int], Optional[str]]:
    """'30mbps-ul-Rs.500' -> (500, 'monthly'); '40mbps-UL-6month-data only' -> (None, 'halfyearly')."""
    g = (group or "").strip()
    if not g:
        return None, None
    price = None
    m = re.search(r"rs\.?\s*(\d{1,6})", g, re.I)
    if m:
        price = int(m.group(1))
    low = g.lower()
    if re.search(r"12\s*months?", low):
        kind = "yearly"
    elif re.search(r"6\s*months?", low):
        kind = "halfyearly"
    elif re.search(r"3\s*months?", low):
        kind = "quarterly"
    else:
        kind = "monthly"
    return price, kind


@dataclass
class PortalRow:
    row: int
    user: str
    name: Optional[str]
    activation: Optional[date]
    expiry: Optional[date]
    plan: Optional[int] = None
    plan_type: Optional[str] = None
    problems: list[str] = field(default_factory=list)


class PortalFormatError(ValueError):
    pass


def _rows_from_file(content: bytes, filename: str) -> list[list[Any]]:
    name = (filename or "").lower()
    if name.endswith((".xlsx", ".xlsm")):
        wb = load_workbook(io.BytesIO(content), read_only=True, data_only=True)
        return [list(r) for r in wb.worksheets[0].iter_rows(values_only=True)]
    text = None
    for enc in ("utf-8-sig", "cp1252", "latin-1"):
        try:
            text = content.decode(enc)
            break
        except UnicodeDecodeError:
            continue
    return list(csv.reader(io.StringIO(text or "")))


def _find(header: list[str], options) -> Optional[int]:
    for opt in options:
        if opt in header:
            return header.index(opt)
    return None


def parse_portal_export(content: bytes, filename: str) -> list[PortalRow]:
    rows = _rows_from_file(content, filename)
    header_at = None
    for i, r in enumerate(rows[:30]):
        norm = [_norm(c) for c in r]
        if _find(norm, _EXPIRY_COLS) is not None and _find(norm, _USER_COLS) is not None:
            header_at = i
            break
    if header_at is None:
        raise PortalFormatError("Could not find the columns 'User Name' and 'Expiration time' in this file.")
    header = [_norm(c) for c in rows[header_at]]
    # Airtel has both "User Name" (SATHEESH_R) and "User ID" (a number): prefer the user name.
    i_user = _find(header, _USER_COLS)
    i_exp = _find(header, _EXPIRY_COLS)
    i_act = _find(header, _ACTIVATION_COLS)
    i_plan = _find(header, _PLAN_COLS)
    i_name = _find(header, _NAME_COLS)
    out: list[PortalRow] = []
    for n, r in enumerate(rows[header_at + 1:], start=header_at + 2):
        def cell(i):
            return r[i] if i is not None and i < len(r) else None
        user = str(cell(i_user) or "").strip()
        if not user:
            continue
        exp_raw = cell(i_exp)
        pr = PortalRow(row=n, user=user, name=(str(cell(i_name)).strip() or None) if cell(i_name) else None,
                       activation=parse_portal_date(cell(i_act)), expiry=parse_portal_date(exp_raw))
        if pr.expiry is None:
            pr.problems.append("Expiry date is blank or could not be read" if not str(exp_raw or "").strip()
                               else f"Expiry date '{exp_raw}' could not be read")
        if i_plan is not None:
            pr.plan, pr.plan_type = plan_from_group(str(cell(i_plan) or ""))
        out.append(pr)
    return out
