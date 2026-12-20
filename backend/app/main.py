from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from sqlalchemy import select, text

from .config import settings
from .core import security
from .db import SessionLocal, engine
from .models import Base, Service, User
from .routers import auth, customers, dashboard, imports, services, users

DEFAULT_SERVICES = [("BSNL", "#185FA5"), ("Airtel", "#D85A30"), ("TIC", "#1D9E75")]


def _check_settings() -> None:
    problems = []
    if len(settings.jwt_secret) < 24:
        problems.append("PCS_JWT_SECRET must be a long random string (24+ characters)")
    if not settings.fernet_key:
        problems.append("PCS_FERNET_KEY is not set")
    if problems:
        raise RuntimeError("; ".join(problems))


def _migrate() -> None:
    """Tiny migrations for columns added after the first release (create_all adds tables, not columns)."""
    with engine.begin() as conn:
        conn.execute(text("ALTER TABLE customers ADD COLUMN IF NOT EXISTS plan_type VARCHAR(10)"))


def _seed() -> None:
    with SessionLocal() as db:
        if db.scalar(select(User.id).limit(1)) is None:
            if len(settings.admin_password) < 8:
                raise RuntimeError("Set PCS_ADMIN_PASSWORD (8+ characters) to create the first admin")
            db.add(User(username=settings.admin_username, full_name=settings.admin_full_name,
                        role="admin", password_hash=security.hash_password(settings.admin_password),
                        must_change_password=True))
        if db.scalar(select(Service.id).limit(1)) is None:
            db.add_all(Service(name=n, color=c) for n, c in DEFAULT_SERVICES)
        db.commit()


@asynccontextmanager
async def lifespan(app: FastAPI):
    _check_settings()
    Base.metadata.create_all(engine)
    _migrate()
    _seed()
    yield


app = FastAPI(title="PCS Customer Manager API", version="0.1.0", lifespan=lifespan)
for module in (auth, users, services, customers, dashboard, imports):
    app.include_router(module.router)


@app.get("/api/health", tags=["system"])
def health():
    return {"status": "ok"}
