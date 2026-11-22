import os


def _bool(name: str, default: bool) -> bool:
    return os.environ.get(name, str(default)).strip().lower() in ("1", "true", "yes")


class Settings:
    database_url = os.environ.get("PCS_DATABASE_URL", "postgresql+psycopg://pcs:pcs@localhost:5432/pcs")
    jwt_secret = os.environ.get("PCS_JWT_SECRET", "")
    fernet_key = os.environ.get("PCS_FERNET_KEY", "")
    admin_username = os.environ.get("PCS_ADMIN_USERNAME", "admin")
    admin_password = os.environ.get("PCS_ADMIN_PASSWORD", "")
    admin_full_name = os.environ.get("PCS_ADMIN_FULL_NAME", "Admin")
    min_gps_accuracy_m = float(os.environ.get("PCS_MIN_GPS_ACCURACY_M", "50"))
    allow_manager_delete = _bool("PCS_ALLOW_MANAGER_DELETE", False)


settings = Settings()
