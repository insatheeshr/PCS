from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..deps import accessible_service_ids, admin_only, audit, current_user, get_db
from ..models import Service, User
from ..schemas import CardFields, ServiceCreate, ServiceOut, ServiceUpdate

router = APIRouter(prefix="/api/services", tags=["services"])

# The password is deliberately not allowed on cards.
CARD_FIELD_OPTIONS = ["name", "nickname", "isp_user_id", "mobile", "plan", "plan_type", "pon_id", "email",
                      "address", "mac", "device_owned_by", "status", "install_date",
                      "installation_status", "expiry_date", "activation_date"]


def _out(s: Service) -> ServiceOut:
    return ServiceOut(id=s.id, name=s.name, color=s.color, is_active=s.is_active,
                      card_fields=list(s.card_fields or []), extra_fields=list(s.extra_fields or []),
                      billing_type=s.billing_type or "postpaid", renewal_url=s.renewal_url)


def _clean_url(url):
    url = (url or "").strip()
    if not url:
        return None
    if not url.lower().startswith(("http://", "https://")):
        raise HTTPException(422, "The renewal website must start with http:// or https://")
    return url


@router.get("", response_model=list[ServiceOut])
def list_services(db: Session = Depends(get_db), user: User = Depends(current_user)):
    stmt = select(Service).order_by(Service.name)
    allowed = accessible_service_ids(db, user)
    if user.role != "admin":
        stmt = stmt.where(Service.is_active.is_(True))
    if allowed is not None:
        stmt = stmt.where(Service.id.in_(allowed))
    return [_out(s) for s in db.scalars(stmt)]


@router.post("", response_model=ServiceOut, status_code=201)
def create_service(body: ServiceCreate, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    """Onboard a new provider. It gets the standard customer fields automatically."""
    if db.scalar(select(Service).where(func.lower(Service.name) == body.name.strip().lower())):
        raise HTTPException(409, "A service with this name already exists")
    service = Service(name=body.name.strip(), color=body.color, extra_fields=body.extra_fields,
                      billing_type=body.billing_type, renewal_url=_clean_url(body.renewal_url))
    db.add(service)
    db.flush()
    audit(db, admin, "create_service", "service", service.id)
    db.commit()
    return _out(service)


@router.patch("/{service_id}", response_model=ServiceOut)
def update_service(service_id: int, body: ServiceUpdate, db: Session = Depends(get_db),
                   admin: User = Depends(admin_only)):
    service = db.get(Service, service_id)
    if service is None:
        raise HTTPException(404, "Service not found")
    data = {k: v for k, v in body.model_dump(exclude_unset=True).items()
            if v is not None or k == "extra_fields"}
    if "renewal_url" in data:
        data["renewal_url"] = _clean_url(data["renewal_url"])
    if "name" in data:
        data["name"] = data["name"].strip()
        clash = db.scalar(select(Service.id).where(
            func.lower(Service.name) == data["name"].lower(), Service.id != service.id))
        if clash:
            raise HTTPException(409, "A service with this name already exists")
    for key, value in data.items():
        setattr(service, key, value)
    audit(db, admin, "update_service", "service", service.id)
    db.commit()
    return _out(service)


@router.put("/{service_id}/card-fields", response_model=ServiceOut)
def set_card_fields(service_id: int, body: CardFields, db: Session = Depends(get_db),
                    admin: User = Depends(admin_only)):
    service = db.get(Service, service_id)
    if service is None:
        raise HTTPException(404, "Service not found")
    allowed = set(CARD_FIELD_OPTIONS) | set(service.extra_fields or [])
    bad = [f for f in body.fields if f not in allowed]
    if bad:
        raise HTTPException(422, f"Cannot show on cards: {', '.join(bad)}")
    service.card_fields = body.fields
    audit(db, admin, "set_card_fields", "service", service.id, fields=body.fields)
    db.commit()
    return _out(service)
