from datetime import date

from app.core import renewal

AIRTEL_CSV = (
    "User Details\n26/12/2026 11:24:37\nUser Details\n"
    "S.No,User Name,User ID,Name,Group,Activation time,Expiration time\n"
    "1,SURUTI_K,5120001,SURUTI KUMARESAN,OTT_100MB_1M,02/12/2026 00:00:00,01/01/2027 12:00:00\n"
    "2,SOWMI_G,5120002,SOWMI,20mbps-UL-12months-data only,19/06/2026 00:00:00,19/06/2027 00:00:00\n"
    "3,BAD_ONE,5120003,X,30mbps-ul-Rs.500,,\n"
).encode()


def test_parse_airtel_export_uses_user_name_and_day_first_dates():
    rows = renewal.parse_portal_export(AIRTEL_CSV, "user_details.csv")
    assert [r.user for r in rows] == ["SURUTI_K", "SOWMI_G", "BAD_ONE"]
    assert rows[0].activation == date(2026, 12, 2)
    assert rows[0].expiry == date(2027, 1, 1)
    assert rows[0].plan_type == "monthly"
    assert rows[1].plan_type == "yearly"
    assert rows[2].problems and rows[2].plan == 500


def test_plan_from_group():
    assert renewal.plan_from_group("40mbps-UL-6month-data only") == (None, "halfyearly")
    assert renewal.plan_from_group("50MBPS-OTT-3MONTHS") == (None, "quarterly")
    assert renewal.plan_from_group("100mbps-ul-Rs.900") == (900, "monthly")
    assert renewal.plan_from_group("") == (None, None)


def test_windows():
    t = date(2026, 12, 30)
    assert renewal.window_bounds("today", t, 5, 15) == (t, t)
    assert renewal.window_bounds("soon", t, 5, 15) == (date(2026, 12, 31), date(2027, 1, 4))
    assert renewal.window_bounds("expired", t, 5, 15) == (date(2026, 12, 15), date(2026, 12, 29))
    assert renewal.window_bounds("missing", t, 5, 15) is None


def test_missing_columns_is_a_clear_error():
    try:
        renewal.parse_portal_export(b"a,b\n1,2\n", "x.csv")
    except renewal.PortalFormatError as exc:
        assert "Expiration" in str(exc)
    else:
        raise AssertionError("expected an error")
