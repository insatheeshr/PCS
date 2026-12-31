"""Field rules agreed for the PCS customer app. Pure Python, no framework imports."""
from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date, datetime
from typing import Any, Optional

PON_RE = re.compile(r"^\d+-\d+(/\d+-\d+)?$")
EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
PLAN_MAX = 999_999

STATUS_ACTIVE = "Active"
STATUS_DEACTIVE = "DeActive"
STATUSES = (STATUS_ACTIVE, STATUS_DEACTIVE)

_DATE_FORMATS = ("%Y-%m-%d", "%m-%d-%y", "%m-%d-%Y", "%m/%d/%y", "%m/%d/%Y")


@dataclass
class Issue:
    field: str
    code: str
    level: str  # "error" | "warning" | "info"
    message: str

    def as_dict(self) -> dict:
        return {"field": self.field, "code": self.code, "level": self.level, "message": self.message}


def clean_text(raw: Any) -> Optional[str]:
    if raw is None:
        return None
    if isinstance(raw, float) and raw.is_integer():
        raw = int(raw)
    text = str(raw).strip()
    return text or None


def is_valid_pon_id(value: str) -> bool:
    return bool(PON_RE.match(value))


def parse_pon_id(raw: Any) -> tuple[Optional[str], Optional[Issue]]:
    """Valid forms: 2-10 or 2-10/3-15. 'a,b' is read as 'a-b' (Excel turned the dash into a comma)."""
    text = clean_text(raw)
    if text is None:
        return None, None
    text = text.replace(" ", "")
    if is_valid_pon_id(text):
        return text, None
    if re.fullmatch(r"\d+,\d+", text):
        converted = text.replace(",", "-")
        return converted, Issue("pon_id", "pon_converted", "info",
                                f"PON ID '{text}' was read as '{converted}'.")
    return None, Issue("pon_id", "pon_invalid", "warning",
                       f"PON ID '{text}' is not in the format 2-10 or 2-10/3-15. Please fix it.")


def parse_plan(raw: Any) -> tuple[Optional[int], Optional[Issue]]:
    """Optional whole number, at most 6 digits."""
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None, None
    value: Optional[int] = None
    if isinstance(raw, bool):
        value = None
    elif isinstance(raw, int):
        value = raw
    elif isinstance(raw, float) and raw.is_integer():
        value = int(raw)
    elif isinstance(raw, str):
        digits = raw.strip().replace(",", "")
        if digits.isdigit():
            value = int(digits)
    if value is None or not 0 <= value <= PLAN_MAX:
        return None, Issue("plan", "plan_invalid", "warning",
                           f"Plan '{raw}' must be a whole number up to 6 digits.")
    return value, None


PLAN_TYPES = {
    "monthly": "monthly", "month": "monthly", "1month": "monthly",
    "quarterly": "quarterly", "quaterly": "quarterly", "3months": "quarterly", "3month": "quarterly",
    "halfyearly": "halfyearly", "halfyear": "halfyearly", "6months": "halfyearly", "6month": "halfyearly",
    "yearly": "yearly", "annual": "yearly", "annually": "yearly", "12months": "yearly", "12month": "yearly",
}


def parse_plan_type(raw: Any) -> tuple[Optional[str], Optional[Issue]]:
    """Optional: Monthly, Quarterly, HalfYearly (Half-yearly) or Yearly."""
    text = clean_text(raw)
    if text is None:
        return None, None
    key = re.sub(r"[\s_\-]", "", text).lower()
    if key in PLAN_TYPES:
        return PLAN_TYPES[key], None
    return None, Issue("plan_type", "plan_type_invalid", "warning",
                       f"Plan type '{text}' is not Monthly, Quarterly, HalfYearly or Yearly.")


def parse_plain_date(raw: Any, field: str, label: str) -> tuple[Optional[date], Optional[Issue]]:
    """Optional date: a real Excel date, 2027-01-01, or day first (01/01/2027, as provider portals write it)."""
    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None, None
    if isinstance(raw, datetime):
        return raw.date(), None
    if isinstance(raw, date):
        return raw, None
    token = str(raw).strip().split()[0]
    for fmt in ("%Y-%m-%d", "%d/%m/%Y", "%d-%m-%Y"):
        try:
            return datetime.strptime(token, fmt).date(), None
        except ValueError:
            continue
    return None, Issue(field, f"{field}_invalid", "warning", f"{label} '{raw}' could not be read.")


def parse_status(raw: Any) -> tuple[Optional[str], Optional[Issue]]:
    text = clean_text(raw)
    if text is None:
        return None, Issue("status", "status_missing", "warning",
                           "Status is blank. Set it to Active or DeActive.")
    key = re.sub(r"[\s_\-]", "", text).lower()
    if key == "active":
        return STATUS_ACTIVE, None
    if key in ("deactive", "deactivated", "inactive", "disconnected"):
        return STATUS_DEACTIVE, None
    return None, Issue("status", "status_invalid", "warning",
                       f"Status '{text}' is not Active or DeActive.")


def normalize_mobile(raw: Any) -> tuple[Optional[str], Optional[Issue]]:
    text = clean_text(raw)
    if text is None:
        return None, None
    digits = re.sub(r"[\s\-+().]", "", text)
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    if digits.isdigit() and len(digits) == 10:
        return digits, None
    return text, Issue("mobile", "mobile_invalid", "warning",
                       f"Mobile '{text}' is not a 10-digit number.")


def parse_email(raw: Any) -> tuple[Optional[str], Optional[Issue]]:
    text = clean_text(raw)
    if text is None:
        return None, None
    if EMAIL_RE.match(text):
        return text, None
    return None, Issue("email", "email_invalid", "warning", f"Email '{text}' looks wrong and was left empty.")


def parse_install_date(
    raw: Any, today: Optional[date] = None
) -> tuple[Optional[date], list[Issue], Optional[date]]:
    """Return (date, issues, suggested_swapped_date).

    The sheet writes month first (11-14-24). Real Excel dates where the day is 12 or less
    may have been read day-first by Excel, so they are flagged with a swapped suggestion.
    """
    today = today or date.today()
    issues: list[Issue] = []
    suggestion: Optional[date] = None
    parsed: Optional[date] = None

    if raw is None or (isinstance(raw, str) and not raw.strip()):
        return None, [Issue("install_date", "install_date_missing", "warning",
                            "Installation date is blank.")], None

    if isinstance(raw, datetime):
        parsed = raw.date()
        from_cell_date = True
    elif isinstance(raw, date):
        parsed = raw
        from_cell_date = True
    else:
        from_cell_date = False
        text = str(raw).strip()
        for fmt in _DATE_FORMATS:
            try:
                parsed = datetime.strptime(text, fmt).date()
                break
            except ValueError:
                continue
        if parsed is None:
            return None, [Issue("install_date", "date_invalid", "warning",
                                f"Installation date '{text}' could not be read.")], None

    if not 2000 <= parsed.year <= today.year + 1:
        return None, [Issue("install_date", "date_out_of_range", "warning",
                            f"Installation date {parsed.isoformat()} is out of range.")], None

    if from_cell_date and parsed.day <= 12 and parsed.day != parsed.month:
        suggestion = date(parsed.year, parsed.day, parsed.month)
        issues.append(Issue("install_date", "date_maybe_swapped", "warning",
                            f"{parsed.isoformat()} may have day and month swapped "
                            f"(would be {suggestion.isoformat()}). Please check."))
    return parsed, issues, suggestion


def parse_geo(raw: Any) -> tuple[Optional[float], Optional[float], Optional[Issue]]:
    text = clean_text(raw)
    if text is None:
        return None, None, None
    m = re.fullmatch(r"\s*(-?\d+(?:\.\d+)?)\s*[,;]\s*(-?\d+(?:\.\d+)?)\s*", text)
    if m:
        lat, lon = float(m.group(1)), float(m.group(2))
        if valid_lat_lon(lat, lon):
            return lat, lon, None
    return None, None, Issue("geo_location", "geo_invalid", "warning",
                             f"Location '{text}' is not 'latitude, longitude'.")


def valid_lat_lon(lat: float, lon: float) -> bool:
    return -90 <= lat <= 90 and -180 <= lon <= 180
