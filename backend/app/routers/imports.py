from __future__ import annotations

import io
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from fastapi.responses import StreamingResponse
from openpyxl import Workbook
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core import importer
from ..deps import admin_only, audit, get_db, secret_box
from ..models import Customer, Service, User

router = APIRouter(prefix="/api", tags=["import and export (admin)"])

MAX_UPLOAD_BYTES = 10 * 1024 * 1024


async def _read_upload(file: UploadFile) -> io.BytesIO:
    content = await file.read()
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, "File is too large (limit 10 MB)")
    return io.BytesIO(content)


def _parse(buf: io.BytesIO, swap: bool):
    try:
        return importer.parse_workbook(buf, swap_ambiguous_dates=swap)
    except importer.ImportFormatError as exc:
        raise HTTPException(400, str(exc))
    except Exception:
        raise HTTPException(400, "The file could not be read. Upload a valid .xlsx file.")


@router.post("/imports/preview")
async def preview_import(service_id: int = Query(...), swap_ambiguous_dates: bool = False,
                         file: UploadFile = File(...), db: Session = Depends(get_db),
                         admin: User = Depends(admin_only)):
    """Check a sheet without saving anything. Passwords are not echoed back."""
    if db.get(Service, service_id) is None:
        raise HTTPException(404, "Service not found")
    rows = _parse(await _read_upload(file), swap_ambiguous_dates)
    existing = {u.lower() for u in db.scalars(
        select(Customer.isp_user_id).where(Customer.service_id == service_id))}
    out = []
    for r in rows:
        d = r.data
        uid = (d.get("isp_user_id") or "").lower()
        out.append({
            "row": r.row_number, "name": d.get("name"), "isp_user_id": d.get("isp_user_id"),
            "install_date": d["install_date"].isoformat() if d.get("install_date") else None,
            "status": d.get("status"), "pon_id": d.get("pon_id"),
            "already_exists": uid in existing,
            "importable": r.importable and uid not in existing,
            "issues": [i.as_dict() for i in r.issues],
        })
    summary = importer.summarize(rows)
    summary["already_exist"] = sum(1 for o in out if o["already_exists"])
    return {"summary": summary, "rows": out}


@router.post("/imports/commit")
async def commit_import(service_id: int = Query(...), swap_ambiguous_dates: bool = False,
                        file: UploadFile = File(...), db: Session = Depends(get_db),
                        admin: User = Depends(admin_only)):
    """Save every importable row. Rows with warnings are saved and flagged for the admin to fix."""
    if db.get(Service, service_id) is None:
        raise HTTPException(404, "Service not found")
    rows = _parse(await _read_upload(file), swap_ambiguous_dates)
    existing = {u.lower() for u in db.scalars(
        select(Customer.isp_user_id).where(Customer.service_id == service_id))}
    box = secret_box()
    created = skipped_invalid = skipped_existing = 0
    for r in rows:
        d = r.data
        if not r.importable:
            skipped_invalid += 1
            continue
        if d["isp_user_id"].lower() in existing:
            skipped_existing += 1
            continue
        warnings = [i.as_dict() for i in r.issues if i.level == "warning"]
        db.add(Customer(
            service_id=service_id, install_date=d["install_date"], name=d["name"],
            nickname=d["nickname"], isp_user_id=d["isp_user_id"],
            password_enc=box.encrypt(d["password"]) if d["password"] else None,
            plan=d["plan"], plan_type=d.get("plan_type"), activation_date=d.get("activation_date"),
            expiry_date=d.get("expiry_date"), pon_id=d["pon_id"], mobile=d["mobile"], email=d["email"],
            address=d["address"], mac=d["mac"], device_owned_by=d["device_owned_by"],
            status=d["status"], installation_status=d["installation_status"],
            installed_by_id=None, latitude=d["latitude"], longitude=d["longitude"],
            location_captured_at=None, updated_by_id=admin.id,
            extra={"custom": {}, "import_warnings": warnings},
        ))
        existing.add(d["isp_user_id"].lower())
        created += 1
    audit(db, admin, "import_excel", "service", service_id, created=created,
          skipped_invalid=skipped_invalid, skipped_existing=skipped_existing)
    db.commit()
    return {"created": created, "skipped_invalid": skipped_invalid, "skipped_existing": skipped_existing}


EXPORT_COLUMNS = [
    ("Inst_date", "install_date"), ("cust_name", "name"), ("nick_name", "nickname"),
    ("user_id", "isp_user_id"), ("password", "_password"), ("plan", "plan"), ("plan_type", "plan_type"), ("pon_id", "pon_id"),
    ("mob_numb", "mobile"), ("email", "email"), ("address", "address"), ("mac", "mac"),
    ("device_owned_by", "device_owned_by"), ("status", "status"),
    ("activation_date", "activation_date"), ("expiry_date", "expiry_date"),
    ("installation_status", "_installed"), ("geo_location", "_geo"),
]


@router.get("/export/{service_id}.xlsx")
def export_service(service_id: int, include_passwords: bool = False, db: Session = Depends(get_db),
                   admin: User = Depends(admin_only)):
    service = db.get(Service, service_id)
    if service is None:
        raise HTTPException(404, "Service not found")
    box = secret_box()
    wb = Workbook()
    ws = wb.active
    ws.title = service.name[:31]
    ws.append([h for h, _ in EXPORT_COLUMNS])
    for c in db.scalars(select(Customer).where(Customer.service_id == service_id)
                        .order_by(func.lower(Customer.name))):
        row = []
        for _, attr in EXPORT_COLUMNS:
            if attr == "_password":
                row.append(box.decrypt(c.password_enc) if include_passwords and c.password_enc else None)
            elif attr == "_installed":
                row.append("Yes" if c.installation_status else "No")
            elif attr == "_geo":
                row.append(f"{c.latitude}, {c.longitude}" if c.latitude is not None else None)
            elif attr == "install_date":
                row.append(c.install_date.isoformat() if c.install_date else None)
            else:
                row.append(getattr(c, attr))
        ws.append(row)
    buf = io.BytesIO()
    wb.save(buf)
    buf.seek(0)
    audit(db, admin, "export_excel", "service", service_id, include_passwords=include_passwords)
    db.commit()
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d")
    return StreamingResponse(
        buf, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{service.name}_{stamp}.xlsx"'})
