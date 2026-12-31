from __future__ import annotations

from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import select, text

from .config import settings
from .core import security
from .db import SessionLocal, engine
from .models import Base, Service, User
from .routers import auth, customers, dashboard, imports, renewals, services, users

AIRTEL_RENEWAL_URL = "https://live.jazenetworks.com/signin"
DEFAULT_SERVICES = [("BSNL", "#185FA5", "postpaid", None),
                    ("Airtel", "#D85A30", "prepaid", AIRTEL_RENEWAL_URL),
                    ("TIC", "#1D9E75", "prepaid", None)]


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

        def has_column(table: str, column: str) -> bool:
            return conn.execute(text(
                "SELECT 1 FROM information_schema.columns WHERE table_name = :t AND column_name = :c"),
                {"t": table, "c": column}).first() is not None

        # Renewals (prepaid services). Existing Airtel / TIC become prepaid the first time only.
        if not has_column("services", "billing_type"):
            conn.execute(text("ALTER TABLE services ADD COLUMN billing_type VARCHAR(10)"))
            conn.execute(text("UPDATE services SET billing_type = CASE WHEN lower(name) IN ('airtel', 'tic') "
                              "THEN 'prepaid' ELSE 'postpaid' END"))
        if not has_column("services", "renewal_url"):
            conn.execute(text("ALTER TABLE services ADD COLUMN renewal_url VARCHAR(300)"))
            conn.execute(text("UPDATE services SET renewal_url = :u WHERE lower(name) = 'airtel'"),
                         {"u": AIRTEL_RENEWAL_URL})
        for column, kind in (("activation_date", "DATE"), ("expiry_date", "DATE"),
                             ("expiry_synced_at", "TIMESTAMPTZ"), ("renewal_note", "TEXT"),
                             ("renewal_note_at", "TIMESTAMPTZ"),
                             ("renewal_note_by_id", "INTEGER REFERENCES users(id)")):
            conn.execute(text(f"ALTER TABLE customers ADD COLUMN IF NOT EXISTS {column} {kind}"))
        conn.execute(text("CREATE INDEX IF NOT EXISTS ix_customers_expiry_date ON customers (expiry_date)"))


def _seed() -> None:
    with SessionLocal() as db:
        if db.scalar(select(User.id).limit(1)) is None:
            if len(settings.admin_password) < 8:
                raise RuntimeError("Set PCS_ADMIN_PASSWORD (8+ characters) to create the first admin")
            db.add(User(username=settings.admin_username, full_name=settings.admin_full_name,
                        role="admin", password_hash=security.hash_password(settings.admin_password),
                        must_change_password=True))
        if db.scalar(select(Service.id).limit(1)) is None:
            db.add_all(Service(name=n, color=c, billing_type=b, renewal_url=u) for n, c, b, u in DEFAULT_SERVICES)
        db.commit()


@asynccontextmanager
async def lifespan(app: FastAPI):
    _check_settings()
    Base.metadata.create_all(engine)
    _migrate()
    _seed()
    yield


app = FastAPI(title="PCS Customer Manager API", version="0.1.0", lifespan=lifespan)
for module in (auth, users, services, customers, dashboard, imports, renewals):
    app.include_router(module.router)


@app.get("/api/health", tags=["system"])
def health():
    return {"status": "ok"}


# The web version of the app (built with mobile/tools/build_web.sh) is served at /app/.
WEB_DIR = Path(__file__).parent / "web"
if (WEB_DIR / "index.html").exists():
    app.mount("/app", StaticFiles(directory=WEB_DIR, html=True), name="web")

    @app.get("/", include_in_schema=False)
    def open_web_app():
        return RedirectResponse("/app/")
