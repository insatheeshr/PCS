import os

from sqlalchemy.engine import URL


def _bool(name: str, default: bool) -> bool:
    return os.environ.get(name, str(default)).strip().lower() in ("1", "true", "yes")


def _database_url():
    """Build the DB address. Using URL.create means passwords with @ : / # are safe."""
    explicit = os.environ.get("PCS_DATABASE_URL")
    if explicit:
        return explicit
    host = os.environ.get("POSTGRES_HOST")
    if host:
        return URL.create(
            "postgresql+psycopg",
            username=os.environ.get("POSTGRES_USER", "pcs"),
            password=os.environ.get("POSTGRES_PASSWORD", ""),
            host=host, port=int(os.environ.get("POSTGRES_PORT", "5432")),
            database=os.environ.get("POSTGRES_DB", "pcs"),
        )
    return "postgresql+psycopg://pcs:pcs@localhost:5432/pcs"


class Settings:
    database_url = _database_url()
    jwt_secret = os.environ.get("PCS_JWT_SECRET", "")
    fernet_key = os.environ.get("PCS_FERNET_KEY", "")
    admin_username = os.environ.get("PCS_ADMIN_USERNAME", "admin")
    admin_password = os.environ.get("PCS_ADMIN_PASSWORD", "")
    admin_full_name = os.environ.get("PCS_ADMIN_FULL_NAME", "Admin")
    min_gps_accuracy_m = float(os.environ.get("PCS_MIN_GPS_ACCURACY_M", "50"))
    allow_manager_delete = _bool("PCS_ALLOW_MANAGER_DELETE", False)
    renewal_days = int(os.environ.get("PCS_RENEWAL_DAYS", "5"))          # "expiring soon" window
    renewal_grace_days = int(os.environ.get("PCS_RENEWAL_GRACE_DAYS", "15"))  # how long expired stay listed


settings = Settings()
