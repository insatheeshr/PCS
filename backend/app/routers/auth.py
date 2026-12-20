from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..config import settings
from ..core import security
from ..deps import audit, current_user, get_db
from ..models import User
from ..schemas import LoginRequest, PasswordChange, ProfileUpdate, TokenOut, UserOut

router = APIRouter(prefix="/api", tags=["auth"])


def user_out(user: User) -> UserOut:
    return UserOut(id=user.id, username=user.username, full_name=user.full_name, mobile=user.mobile,
                   email=user.email, role=user.role, is_active=user.is_active,
                   must_change_password=user.must_change_password, language=user.language,
                   service_ids=[s.id for s in user.services])


@router.post("/auth/login", response_model=TokenOut)
def login(body: LoginRequest, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(func.lower(User.username) == body.username.strip().lower()))
    if user is None or not security.verify_password(body.password, user.password_hash):
        raise HTTPException(401, "Wrong username or password")
    if not user.is_active:
        raise HTTPException(403, "This account is switched off. Ask your admin.")
    audit(db, user, "login", "user", user.id)
    db.commit()
    return TokenOut(access_token=security.create_token(settings.jwt_secret, user.id, user.role),
                    must_change_password=user.must_change_password)


@router.get("/me", response_model=UserOut)
def me(user: User = Depends(current_user)):
    return user_out(user)


@router.patch("/me", response_model=UserOut)
def update_me(body: ProfileUpdate, user: User = Depends(current_user), db: Session = Depends(get_db)):
    for key, value in body.model_dump(exclude_unset=True).items():
        setattr(user, key, value)
    audit(db, user, "update_profile", "user", user.id)
    db.commit()
    return user_out(user)


@router.post("/me/password", status_code=204)
def change_my_password(body: PasswordChange, user: User = Depends(current_user),
                       db: Session = Depends(get_db)):
    if not security.verify_password(body.current_password, user.password_hash):
        raise HTTPException(400, "Current password is wrong")
    user.password_hash = security.hash_password(body.new_password)
    user.must_change_password = False
    audit(db, user, "change_password", "user", user.id)
    db.commit()
