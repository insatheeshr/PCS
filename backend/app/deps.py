from __future__ import annotations

from typing import Iterator, Optional

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from .config import settings
from .core import security
from .db import SessionLocal
from .models import AuditLog, Service, User

bearer = HTTPBearer(auto_error=False)

# Who may do what. Decisions marked "confirm" are listed in the README.
CAN_WRITE = {"admin", "manager", "staff"}
CAN_REVEAL_PASSWORD = {"admin", "manager", "staff"}  # owner decision: staff may view; every view is logged
SEES_ALL_SERVICES = {"admin", "manager"}
FULL_DASHBOARD = {"admin", "manager"}


def get_db() -> Iterator[Session]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def current_user(
    creds: Optional[HTTPAuthorizationCredentials] = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    if creds is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Not signed in")
    try:
        claims = security.decode_token(settings.jwt_secret, creds.credentials)
    except jwt.PyJWTError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Session expired. Sign in again.")
    user = db.get(User, int(claims["sub"]))
    if user is None or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Account is not active")
    return user


def require_roles(*roles: str):
    def checker(user: User = Depends(current_user)) -> User:
        if user.role not in roles:
            raise HTTPException(status.HTTP_403_FORBIDDEN, "You do not have access to this action")
        return user
    return checker


admin_only = require_roles("admin")
writers = require_roles(*CAN_WRITE)


def accessible_service_ids(db: Session, user: User) -> Optional[list[int]]:
    """None means every service."""
    if user.role in SEES_ALL_SERVICES:
        return None
    return [s.id for s in user.services if s.is_active]


def require_service_access(db: Session, user: User, service_id: int) -> Service:
    service = db.get(Service, service_id)
    if service is None:
        raise HTTPException(404, "Service not found")
    allowed = accessible_service_ids(db, user)
    if allowed is not None and service_id not in allowed:
        raise HTTPException(403, "You do not have access to this service")
    if not service.is_active and user.role != "admin":
        raise HTTPException(403, "This service is switched off")
    return service


def audit(db: Session, user: Optional[User], action: str, entity: str,
          entity_id: Optional[int] = None, **detail) -> None:
    db.add(AuditLog(user_id=user.id if user else None, action=action, entity=entity,
                    entity_id=entity_id, detail=detail))


from functools import lru_cache  # noqa: E402


@lru_cache
def secret_box() -> security.SecretBox:
    return security.SecretBox(settings.fernet_key)
