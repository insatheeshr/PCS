from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..config import settings
from ..deps import (CAN_REVEAL_PASSWORD, accessible_service_ids, admin_only, audit, current_user,
                    get_db, require_roles, require_service_access, secret_box, writers)
from ..models import Customer, User
from ..timeutil import to_ist_date, today_ist
from ..schemas import (CustomerCreate, CustomerList, CustomerOut, CustomerUpdate, InstallComplete,
                       LocationOverride, LocationReading, RenewalNote)

router = APIRouter(prefix="/api/customers", tags=["customers"])

SEARCH_COLUMNS = (Customer.name, Customer.nickname, Customer.isp_user_id, Customer.mobile,
                  Customer.email, Customer.address, Customer.mac, Customer.pon_id,
                  Customer.device_owned_by)


def to_out(c: Customer, reveal_password: Optional[str] = None) -> CustomerOut:
    extra = c.extra or {}
    return CustomerOut(
        id=c.id, service_id=c.service_id, install_date=c.install_date, name=c.name,
        nickname=c.nickname, isp_user_id=c.isp_user_id, has_password=bool(c.password_enc),
        password=reveal_password, plan=c.plan, plan_type=c.plan_type, pon_id=c.pon_id, mobile=c.mobile, email=c.email,
        address=c.address, mac=c.mac, device_owned_by=c.device_owned_by, status=c.status,
        status_changed_on=c.status_changed_on, installation_status=c.installation_status,
        latitude=c.latitude, longitude=c.longitude,
        location_missing=bool(c.installation_status and c.latitude is None),
        location_captured_at=c.location_captured_at,
        activation_date=c.activation_date, expiry_date=c.expiry_date,
        days_left=(c.expiry_date - today_ist()).days if c.expiry_date else None,
        expiry_synced_at=c.expiry_synced_at, renewal_note=c.renewal_note,
        renewal_note_at=c.renewal_note_at,
        renewal_note_by=c.renewal_note_by.full_name if c.renewal_note_by else None,
        import_warnings=extra.get("import_warnings", []),
        custom_fields=extra.get("custom", {}),
    )


def _get_customer(db: Session, user: User, customer_id: int) -> Customer:
    customer = db.get(Customer, customer_id)
    if customer is None:
        raise HTTPException(404, "Customer not found")
    require_service_access(db, user, customer.service_id)
    return customer


def _check_custom(service, custom: Optional[dict]) -> dict:
    custom = custom or {}
    unknown = [k for k in custom if k not in (service.extra_fields or [])]
    if unknown:
        raise HTTPException(422, f"Unknown custom field(s): {', '.join(unknown)}")
    return {k: val for k, val in custom.items() if val not in (None, "")}


def _check_reading(r: LocationReading) -> datetime:
    if r.is_mock:
        raise HTTPException(422, "A fake (mock) location was detected. Turn off any fake-location app and try again.")
    if r.accuracy_m > settings.min_gps_accuracy_m:
        raise HTTPException(
            422, f"GPS accuracy is only about {round(r.accuracy_m)} m. Wait for a better signal "
                 f"({settings.min_gps_accuracy_m:.0f} m or better) and try again.")
    now = datetime.now(timezone.utc)
    when = r.captured_at or now
    if when.tzinfo is None:
        when = when.replace(tzinfo=timezone.utc)
    if when > now + timedelta(minutes=5):
        raise HTTPException(422, "The capture time is in the future")
    return when


@router.get("", response_model=CustomerList)
def list_customers(
    service_id: Optional[int] = None,
    q: Optional[str] = Query(default=None, description="Search name, phone or any text column"),
    status: Optional[str] = Query(default=None, pattern="^(Active|DeActive|missing)$"),
    installation: Optional[str] = Query(default=None, pattern="^(pending|done)$"),
    location: Optional[str] = Query(default=None, pattern="^(missing|captured)$"),
    renewal: Optional[str] = Query(default=None, pattern="^(expired|today|soon|missing)$",
                                   description="Prepaid renewal tile; sorted by expiry date"),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
    user: User = Depends(current_user),
):
    allowed = accessible_service_ids(db, user)
    conditions = []
    if service_id is not None:
        require_service_access(db, user, service_id)
        conditions.append(Customer.service_id == service_id)
    elif allowed is not None:
        conditions.append(Customer.service_id.in_(allowed))
    if q and q.strip():
        like = f"%{q.strip()}%"
        conditions.append(or_(*[col.ilike(like) for col in SEARCH_COLUMNS]))
    if status == "missing":
        conditions.append(Customer.status.is_(None))
    elif status:
        conditions.append(Customer.status == status)
    if installation == "pending":
        conditions.append(Customer.installation_status.is_(False))
    elif installation == "done":
        conditions.append(Customer.installation_status.is_(True))
    if location == "missing":
        conditions.append(Customer.installation_status.is_(True))
        conditions.append(Customer.latitude.is_(None))
    elif location == "captured":
        conditions.append(Customer.latitude.is_not(None))

    order = [func.lower(Customer.name), Customer.id]
    if renewal:
        from .renewals import renewal_conditions  # local import avoids a cycle
        conditions += renewal_conditions(renewal)
        order = [Customer.expiry_date.asc().nulls_last(), func.lower(Customer.name), Customer.id]

    total = db.scalar(select(func.count()).select_from(Customer).where(*conditions)) or 0
    rows = db.scalars(select(Customer).where(*conditions)
                      .order_by(*order).limit(limit).offset(offset))
    return CustomerList(items=[to_out(c) for c in rows], total=total)


@router.post("", response_model=CustomerOut, status_code=201)
def create_customer(body: CustomerCreate, db: Session = Depends(get_db), user: User = Depends(writers)):
    service = require_service_access(db, user, body.service_id)
    exists = db.scalar(select(Customer.id).where(
        Customer.service_id == body.service_id,
        func.lower(Customer.isp_user_id) == body.isp_user_id.lower()))
    if exists:
        raise HTTPException(409, "A customer with this UserId already exists in this service")
    data = body.model_dump(exclude={"password", "custom_fields"})
    customer = Customer(**data, installation_status=False, updated_by_id=user.id)
    if body.password:
        customer.password_enc = secret_box().encrypt(body.password)
    customer.extra = {"custom": _check_custom(service, body.custom_fields)}
    db.add(customer)
    db.flush()
    audit(db, user, "create_customer", "customer", customer.id, service_id=body.service_id)
    db.commit()
    return to_out(customer)


@router.get("/{customer_id}", response_model=CustomerOut)
def get_customer(customer_id: int, reveal_password: bool = False, db: Session = Depends(get_db),
                 user: User = Depends(current_user)):
    customer = _get_customer(db, user, customer_id)
    plain = None
    if reveal_password:
        if user.role not in CAN_REVEAL_PASSWORD:
            raise HTTPException(403, "You are not allowed to view customer passwords")
        if customer.password_enc:
            try:
                plain = secret_box().decrypt(customer.password_enc)
            except ValueError as exc:
                raise HTTPException(500, str(exc))
        audit(db, user, "view_password", "customer", customer.id)
        db.commit()
    return to_out(customer, plain)


@router.patch("/{customer_id}", response_model=CustomerOut)
def update_customer(customer_id: int, body: CustomerUpdate, db: Session = Depends(get_db),
                    user: User = Depends(writers)):
    customer = _get_customer(db, user, customer_id)
    data = body.model_dump(exclude_unset=True)
    if "install_date" in data and user.role != "admin":
        raise HTTPException(403, "Only the admin can change the installation date")
    if "isp_user_id" in data and data["isp_user_id"].lower() != customer.isp_user_id.lower():
        clash = db.scalar(select(Customer.id).where(
            Customer.service_id == customer.service_id,
            func.lower(Customer.isp_user_id) == data["isp_user_id"].lower()))
        if clash:
            raise HTTPException(409, "Another customer already has this UserId")
    password = data.pop("password", None)
    custom = data.pop("custom_fields", None)
    if "status" in data and data["status"] != customer.status:
        customer.status_changed_on = today_ist()
    for key, value in data.items():
        setattr(customer, key, value)
    if password:
        customer.password_enc = secret_box().encrypt(password)
    if custom is not None:
        merged = dict((customer.extra or {}).get("custom", {}))
        merged.update(_check_custom(customer.service, custom))
        customer.extra = {**(customer.extra or {}), "custom": merged}
    customer.updated_by_id = user.id
    audit(db, user, "update_customer", "customer", customer.id,
          changed=sorted(list(data) + (["password"] if password else [])))
    db.commit()
    return to_out(customer)


@router.post("/{customer_id}/renewal-note", response_model=CustomerOut)
def add_renewal_note(customer_id: int, body: RenewalNote, db: Session = Depends(get_db),
                     user: User = Depends(writers)):
    """Staff record the result of a renewal call, e.g. 'Will pay on 2 Jan'."""
    customer = _get_customer(db, user, customer_id)
    customer.renewal_note = body.note.strip()
    customer.renewal_note_at = datetime.now(timezone.utc)
    customer.renewal_note_by_id = user.id
    audit(db, user, "renewal_note", "customer", customer.id, note=customer.renewal_note)
    db.commit()
    db.refresh(customer)
    return to_out(customer)


@router.delete("/{customer_id}", status_code=204)
def delete_customer(customer_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    allowed = user.role == "admin" or (user.role == "manager" and settings.allow_manager_delete)
    if not allowed:
        raise HTTPException(403, "You are not allowed to delete customers")
    customer = _get_customer(db, user, customer_id)
    audit(db, user, "delete_customer", "customer", customer.id, name=customer.name)
    db.delete(customer)
    db.commit()


@router.post("/{customer_id}/installation", response_model=CustomerOut)
def complete_installation(customer_id: int, body: InstallComplete, db: Session = Depends(get_db),
                          user: User = Depends(writers)):
    """Staff confirm the device is installed. The phone sends the GPS reading; nobody types it."""
    customer = _get_customer(db, user, customer_id)
    if customer.installation_status:
        raise HTTPException(409, "This installation is already marked as done")
    when = _check_reading(body.location)
    customer.installation_status = True
    customer.install_date = to_ist_date(when)
    customer.installed_by_id = user.id
    if body.pon_id:
        customer.pon_id = body.pon_id
    _apply_reading(customer, body.location, user, when)
    customer.updated_by_id = user.id
    audit(db, user, "complete_installation", "customer", customer.id,
          lat=body.location.latitude, lon=body.location.longitude, accuracy_m=body.location.accuracy_m)
    db.commit()
    return to_out(customer)


@router.post("/{customer_id}/location", response_model=CustomerOut)
def capture_location(customer_id: int, body: LocationReading, db: Session = Depends(get_db),
                     user: User = Depends(writers)):
    """Location to-do for installed customers that have no coordinates yet."""
    customer = _get_customer(db, user, customer_id)
    if not customer.installation_status:
        raise HTTPException(409, "Complete the installation first")
    if customer.latitude is not None:
        raise HTTPException(409, "A location is already saved. Ask the admin to correct it.")
    when = _check_reading(body)
    _apply_reading(customer, body, user, when)
    customer.updated_by_id = user.id
    audit(db, user, "capture_location", "customer", customer.id,
          lat=body.latitude, lon=body.longitude, accuracy_m=body.accuracy_m)
    db.commit()
    return to_out(customer)


@router.put("/{customer_id}/location", response_model=CustomerOut)
def override_location(customer_id: int, body: LocationOverride, db: Session = Depends(get_db),
                      admin: User = Depends(admin_only)):
    customer = _get_customer(db, admin, customer_id)
    audit(db, admin, "override_location", "customer", customer.id,
          old=[customer.latitude, customer.longitude], new=[body.latitude, body.longitude])
    customer.latitude, customer.longitude = body.latitude, body.longitude
    customer.location_accuracy_m = None
    customer.location_captured_by_id = admin.id
    customer.location_captured_at = datetime.now(timezone.utc)
    db.commit()
    return to_out(customer)


@router.post("/{customer_id}/installation/undo", response_model=CustomerOut)
def undo_installation(customer_id: int, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    customer = _get_customer(db, admin, customer_id)
    audit(db, admin, "undo_installation", "customer", customer.id)
    customer.installation_status = False
    customer.installed_by_id = None
    customer.install_date = None
    db.commit()
    return to_out(customer)


def _apply_reading(customer: Customer, r: LocationReading, user: User, when: datetime) -> None:
    customer.latitude, customer.longitude = r.latitude, r.longitude
    customer.location_accuracy_m = r.accuracy_m
    customer.location_captured_by_id = user.id
    customer.location_captured_at = when
