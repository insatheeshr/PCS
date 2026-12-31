"""Renewals for prepaid services: the counts on the dashboard and the provider file sync."""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..config import settings
from ..core import renewal
from ..deps import accessible_service_ids, audit, current_user, get_db, require_roles, require_service_access
from ..models import Customer, Service, User
from ..timeutil import today_ist

router = APIRouter(prefix="/api/renewals", tags=["renewals"])
MAX_UPLOAD_BYTES = 10 * 1024 * 1024
sync_roles = require_roles("admin", "manager")


def renewal_conditions(window: str, today=None) -> list:
    """Filters for one renewal tile. Only prepaid services and customers not switched off."""
    today = today or today_ist()
    conds = [Customer.service.has(Service.billing_type == "prepaid"),
             or_(Customer.status.is_(None), Customer.status != "DeActive")]
    bounds = renewal.window_bounds(window, today, settings.renewal_days, settings.renewal_grace_days)
    if bounds is None:
        conds.append(Customer.expiry_date.is_(None))
    else:
        conds += [Customer.expiry_date >= bounds[0], Customer.expiry_date <= bounds[1]]
    return conds


@router.get("/summary")
def summary(service_id: Optional[int] = None, db: Session = Depends(get_db),
            user: User = Depends(current_user)):
    stmt = select(Service).where(Service.is_active.is_(True), Service.billing_type == "prepaid")
    allowed = accessible_service_ids(db, user)
    if service_id is not None:
        require_service_access(db, user, service_id)
        stmt = stmt.where(Service.id == service_id)
    elif allowed is not None:
        stmt = stmt.where(Service.id.in_(allowed))
    services = list(db.scalars(stmt.order_by(Service.name)))
    today = today_ist()
    out_services = []
    totals = {w: 0 for w in renewal.WINDOWS}
    for s in services:
        counts = {}
        for w in renewal.WINDOWS:
            counts[w] = db.scalar(select(func.count()).select_from(Customer).where(
                Customer.service_id == s.id, *renewal_conditions(w, today))) or 0
            totals[w] += counts[w]
        out_services.append({"id": s.id, "name": s.name, "color": s.color,
                             "renewal_url": s.renewal_url, **counts})
    return {"days": settings.renewal_days, "grace_days": settings.renewal_grace_days,
            "as_of": today.isoformat(), **totals, "services": out_services}


@router.post("/sync")
async def sync(service_id: int = Query(...), apply: bool = False, file: UploadFile = File(...),
               db: Session = Depends(get_db), user: User = Depends(sync_roles)):
    """Update activation and expiry dates from the provider's customer list (CSV or Excel).

    apply=false only shows what would change. Customers are matched on their UserId.
    Nobody is switched off: customers missing from the file are listed for staff to check.
    """
    service = db.get(Service, service_id)
    if service is None:
        raise HTTPException(404, "Service not found")
    content = await file.read()
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, "File is too large (limit 10 MB)")
    try:
        rows = renewal.parse_portal_export(content, file.filename or "")
    except renewal.PortalFormatError as exc:
        raise HTTPException(400, str(exc))
    except Exception:
        raise HTTPException(400, "The file could not be read. Upload the CSV or Excel file from the provider.")

    customers = {c.isp_user_id.lower(): c for c in db.scalars(
        select(Customer).where(Customer.service_id == service_id))}
    today = today_ist()
    now = datetime.now(timezone.utc)
    updated, unchanged, reactivated, problems, not_in_app = [], 0, [], [], []
    seen = set()
    for r in rows:
        key = r.user.lower()
        if key in seen:
            continue
        seen.add(key)
        if r.problems:
            problems.append({"row": r.row, "user": r.user, "message": "; ".join(r.problems)})
            continue
        c = customers.get(key)
        if c is None:
            not_in_app.append({"user": r.user, "name": r.name,
                               "expiry_date": r.expiry.isoformat() if r.expiry else None})
            continue
        changes = {}
        if r.expiry != c.expiry_date:
            changes["expiry_date"] = (c.expiry_date, r.expiry)
        if r.activation and r.activation != c.activation_date:
            changes["activation_date"] = (c.activation_date, r.activation)
        if r.plan_type and r.plan_type != c.plan_type:
            changes["plan_type"] = (c.plan_type, r.plan_type)
        if r.plan is not None and r.plan != c.plan:
            changes["plan"] = (c.plan, r.plan)
        wake = r.expiry >= today and c.status != "Active"
        if apply:
            for k, (_, new) in changes.items():
                setattr(c, k, new)
            c.expiry_synced_at = now
            if wake:
                c.status = "Active"
                c.status_changed_on = today
            if changes or wake:
                c.updated_by_id = user.id
        if wake:
            reactivated.append({"user": c.isp_user_id, "name": c.name})
        if changes:
            updated.append({"user": c.isp_user_id, "name": c.name,
                            "changes": {k: [str(o) if o is not None else None, str(n)]
                                        for k, (o, n) in changes.items()}})
        else:
            unchanged += 1
    missing_from_file = [{"id": c.id, "user": c.isp_user_id, "name": c.name, "mobile": c.mobile}
                         for k, c in sorted(customers.items())
                         if k not in seen and c.status == "Active"]
    result = {
        "applied": apply, "rows_in_file": len(rows), "matched": len(updated) + unchanged,
        "updated": len(updated), "unchanged": unchanged, "reactivated": len(reactivated),
        "problems": problems, "not_in_app": not_in_app, "missing_from_file": missing_from_file,
        "updated_list": updated[:300], "reactivated_list": reactivated,
    }
    if apply:
        audit(db, user, "renewal_sync", "service", service_id, file=file.filename,
              updated=len(updated), unchanged=unchanged, reactivated=len(reactivated),
              not_in_app=len(not_in_app), missing_from_file=len(missing_from_file))
        db.commit()
    return result
