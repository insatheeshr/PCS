from __future__ import annotations

from datetime import date, timedelta
from typing import Optional

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..deps import FULL_DASHBOARD, accessible_service_ids, current_user, get_db, require_service_access
from ..models import Customer, Service, User
from ..timeutil import today_ist

router = APIRouter(prefix="/api/dashboard", tags=["dashboard"])


def _month_start(d: date, back: int = 0) -> date:
    month_index = d.year * 12 + (d.month - 1) - back
    return date(month_index // 12, month_index % 12 + 1, 1)


@router.get("")
def dashboard(service_id: Optional[int] = None, db: Session = Depends(get_db),
              user: User = Depends(current_user)):
    allowed = accessible_service_ids(db, user)
    if service_id is not None:
        require_service_access(db, user, service_id)
        scope = [service_id]
    else:
        stmt = select(Service.id).where(Service.is_active.is_(True))
        if allowed is not None:
            stmt = stmt.where(Service.id.in_(allowed))
        scope = list(db.scalars(stmt))
    in_scope = Customer.service_id.in_(scope)
    today = today_ist()
    week_start = today - timedelta(days=today.weekday())  # Monday
    month_start = _month_start(today)
    last_month_start = _month_start(today, 1)

    def count(*conds) -> int:
        return db.scalar(select(func.count()).select_from(Customer).where(in_scope, *conds)) or 0

    # Active / DeActive / no status, for each service
    per_service = {sid: {"active": 0, "deactive": 0, "no_status": 0} for sid in scope}
    for sid, status, n in db.execute(select(Customer.service_id, Customer.status, func.count())
                                     .where(in_scope).group_by(Customer.service_id, Customer.status)):
        key = {"Active": "active", "DeActive": "deactive"}.get(status, "no_status")
        per_service[sid][key] += n
    names = {s.id: s for s in db.scalars(select(Service).where(Service.id.in_(scope or [0])))}
    by_service = [{"service_id": sid, "name": names[sid].name, "color": names[sid].color,
                   "total": sum(c.values()), **c} for sid, c in per_service.items() if sid in names]

    totals = {k: sum(row[k] for row in by_service) for k in ("active", "deactive", "no_status")}
    result = {
        "total": sum(totals.values()),
        **totals,
        "new_this_week": count(Customer.installation_status.is_(True), Customer.install_date >= week_start),
        "new_this_month": count(Customer.installation_status.is_(True), Customer.install_date >= month_start),
        "new_last_month": count(Customer.installation_status.is_(True),
                                Customer.install_date >= last_month_start,
                                Customer.install_date < month_start),
        "pending_installations": count(Customer.installation_status.is_(False)),
        "by_service": by_service,
    }
    if user.role not in FULL_DASHBOARD:
        return result  # staff and viewers see counts only for their own services

    monthly = []
    for back in range(5, -1, -1):
        start = _month_start(today, back)
        end = _month_start(today, back - 1) if back > 0 else _month_start(today, -1)
        monthly.append({"month": start.strftime("%Y-%m"),
                        "count": count(Customer.installation_status.is_(True),
                                       Customer.install_date >= start, Customer.install_date < end)})
    owners = {(o or "Unknown"): n for o, n in db.execute(
        select(Customer.device_owned_by, func.count()).where(in_scope).group_by(Customer.device_owned_by))}
    dup_mobiles = select(Customer.mobile).where(in_scope, Customer.mobile.is_not(None)) \
        .group_by(Customer.mobile).having(func.count() > 1)
    result.update({
        "installs_per_month": monthly,
        "modem_owned_by": owners,
        "needs_attention": {
            "status_missing": count(Customer.status.is_(None)),
            "mobile_missing": count(Customer.mobile.is_(None)),
            "duplicate_mobiles": db.scalar(select(func.count()).select_from(dup_mobiles.subquery())) or 0,
            "installation_pending": result["pending_installations"],
            "location_missing": count(Customer.installation_status.is_(True), Customer.latitude.is_(None)),
            "location_missing_by_service": [
                {"service_id": sid, "name": names[sid].name,
                 "count": db.scalar(select(func.count()).select_from(Customer).where(
                     Customer.service_id == sid, Customer.installation_status.is_(True),
                     Customer.latitude.is_(None))) or 0}
                for sid in per_service if sid in names],
        },
    })
    return result
