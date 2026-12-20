from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core import security
from ..deps import admin_only, audit, get_db
from ..models import Service, User
from ..schemas import UserCreate, UserOut, UserUpdate
from .auth import user_out

router = APIRouter(prefix="/api/users", tags=["users (admin)"])


def _services(db: Session, ids: list[int]) -> list[Service]:
    found = list(db.scalars(select(Service).where(Service.id.in_(ids)))) if ids else []
    if len(found) != len(set(ids)):
        raise HTTPException(422, "One or more services do not exist")
    return found


@router.get("", response_model=list[UserOut])
def list_users(db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    return [user_out(u) for u in db.scalars(select(User).order_by(User.full_name))]


@router.post("", response_model=UserOut, status_code=201)
def create_user(body: UserCreate, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    if db.scalar(select(User).where(func.lower(User.username) == body.username.lower())):
        raise HTTPException(409, "That username is already used")
    user = User(username=body.username.strip(), full_name=body.full_name, mobile=body.mobile,
                email=body.email, role=body.role, password_hash=security.hash_password(body.password),
                must_change_password=True)
    user.services = _services(db, body.service_ids)
    db.add(user)
    db.flush()
    audit(db, admin, "create_user", "user", user.id, role=user.role)
    db.commit()
    return user_out(user)


@router.get("/{user_id}", response_model=UserOut)
def get_user(user_id: int, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(404, "User not found")
    return user_out(user)


@router.patch("/{user_id}", response_model=UserOut)
def update_user(user_id: int, body: UserUpdate, db: Session = Depends(get_db),
                admin: User = Depends(admin_only)):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(404, "User not found")
    data = body.model_dump(exclude_unset=True)
    if user.id == admin.id and (data.get("role", "admin") != "admin" or data.get("is_active") is False):
        raise HTTPException(400, "You cannot remove your own admin access")
    service_ids = data.pop("service_ids", None)
    for key, value in data.items():
        setattr(user, key, value)
    if service_ids is not None:
        user.services = _services(db, service_ids)
    audit(db, admin, "update_user", "user", user.id, changed=sorted(data) + (["service_ids"] if service_ids is not None else []))
    db.commit()
    return user_out(user)


@router.post("/{user_id}/reset-password")
def reset_password(user_id: int, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    """Admin sets a temporary password. The old password cannot be read back, by design."""
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(404, "User not found")
    temp = security.temporary_password()
    user.password_hash = security.hash_password(temp)
    user.must_change_password = True
    audit(db, admin, "reset_password", "user", user.id)
    db.commit()
    return {"temporary_password": temp, "must_change_password": True}
