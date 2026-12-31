from __future__ import annotations

from datetime import date, datetime
from typing import Annotated, Optional

from pydantic import AfterValidator, BaseModel, Field, field_validator

from .core import validators as v
from .models import ROLES


def _check_pon(value: Optional[str]) -> Optional[str]:
    if value is None or value == "":
        return None
    value = value.replace(" ", "")
    if not v.is_valid_pon_id(value):
        raise ValueError("PON ID must look like 2-10 or 2-10/3-15")
    return value


def _check_email(value: Optional[str]) -> Optional[str]:
    if value is None or value == "":
        return None
    if not v.EMAIL_RE.match(value):
        raise ValueError("Email format is not valid")
    return value


PonId = Annotated[Optional[str], AfterValidator(_check_pon)]
OptEmail = Annotated[Optional[str], AfterValidator(_check_email)]


class LoginRequest(BaseModel):
    username: str
    password: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    must_change_password: bool = False


class UserOut(BaseModel):
    id: int
    username: str
    full_name: str
    mobile: Optional[str]
    email: Optional[str]
    role: str
    is_active: bool
    must_change_password: bool
    language: str
    service_ids: list[int] = []


class UserCreate(BaseModel):
    username: str = Field(min_length=3, max_length=64)
    full_name: str = Field(min_length=1, max_length=120)
    mobile: Optional[str] = None
    email: OptEmail = None
    role: str = "staff"
    password: str = Field(min_length=8)
    service_ids: list[int] = []

    @field_validator("role")
    @classmethod
    def _role(cls, value: str) -> str:
        if value not in ROLES:
            raise ValueError(f"role must be one of {', '.join(ROLES)}")
        return value



class UserUpdate(BaseModel):
    full_name: Optional[str] = None
    mobile: Optional[str] = None
    email: OptEmail = None
    role: Optional[str] = None
    is_active: Optional[bool] = None
    language: Optional[str] = None
    service_ids: Optional[list[int]] = None

    @field_validator("role")
    @classmethod
    def _role(cls, value):
        if value is not None and value not in ROLES:
            raise ValueError(f"role must be one of {', '.join(ROLES)}")
        return value



class ProfileUpdate(BaseModel):
    """What a user may change about themselves. Role and service access are admin-only."""
    full_name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    mobile: Optional[str] = None
    email: OptEmail = None
    language: Optional[str] = Field(default=None, pattern="^(en|ta)$")



class PasswordChange(BaseModel):
    current_password: str
    new_password: str = Field(min_length=8)


class ServiceOut(BaseModel):
    id: int
    name: str
    color: str
    is_active: bool
    card_fields: list[str]
    extra_fields: list[str]
    billing_type: str = "postpaid"
    renewal_url: Optional[str] = None


class ServiceCreate(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    color: str = Field(default="#185FA5", pattern="^#[0-9A-Fa-f]{6}$")
    extra_fields: list[str] = []
    billing_type: str = Field(default="postpaid", pattern="^(prepaid|postpaid)$")
    renewal_url: Optional[str] = Field(default=None, max_length=300)


class ServiceUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=80)
    color: Optional[str] = Field(default=None, pattern="^#[0-9A-Fa-f]{6}$")
    is_active: Optional[bool] = None
    extra_fields: Optional[list[str]] = None
    billing_type: Optional[str] = Field(default=None, pattern="^(prepaid|postpaid)$")
    renewal_url: Optional[str] = Field(default=None, max_length=300)  # "" clears it


class CardFields(BaseModel):
    fields: list[str]


class CustomerBase(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    nickname: Optional[str] = None
    isp_user_id: str = Field(min_length=1, max_length=120)
    plan: Optional[int] = Field(default=None, ge=0, le=v.PLAN_MAX)
    plan_type: Optional[str] = Field(default=None, pattern="^(monthly|quarterly|halfyearly|yearly)$")
    pon_id: PonId = None
    mobile: Optional[str] = None
    email: OptEmail = None
    address: Optional[str] = None
    mac: Optional[str] = None
    device_owned_by: Optional[str] = None
    activation_date: Optional[date] = None
    expiry_date: Optional[date] = None



class CustomerCreate(CustomerBase):
    service_id: int
    status: str
    password: Optional[str] = None
    custom_fields: Optional[dict[str, Optional[str]]] = None

    @field_validator("status")
    @classmethod
    def _status(cls, value: str) -> str:
        if value not in v.STATUSES:
            raise ValueError("status must be Active or DeActive")
        return value


class CustomerUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=200)
    nickname: Optional[str] = None
    isp_user_id: Optional[str] = Field(default=None, min_length=1, max_length=120)
    plan: Optional[int] = Field(default=None, ge=0, le=v.PLAN_MAX)
    plan_type: Optional[str] = Field(default=None, pattern="^(monthly|quarterly|halfyearly|yearly)$")
    pon_id: PonId = None
    mobile: Optional[str] = None
    email: OptEmail = None
    address: Optional[str] = None
    mac: Optional[str] = None
    device_owned_by: Optional[str] = None
    status: Optional[str] = None
    password: Optional[str] = None
    install_date: Optional[date] = None  # admin only
    activation_date: Optional[date] = None
    expiry_date: Optional[date] = None
    custom_fields: Optional[dict[str, Optional[str]]] = None


    @field_validator("status")
    @classmethod
    def _status(cls, value):
        if value is not None and value not in v.STATUSES:
            raise ValueError("status must be Active or DeActive")
        return value


class CustomerOut(BaseModel):
    id: int
    service_id: int
    install_date: Optional[date]
    name: str
    nickname: Optional[str]
    isp_user_id: str
    has_password: bool
    password: Optional[str] = None  # only filled when a permitted role asks to reveal it
    plan: Optional[int]
    plan_type: Optional[str] = None
    pon_id: Optional[str]
    mobile: Optional[str]
    email: Optional[str]
    address: Optional[str]
    mac: Optional[str]
    device_owned_by: Optional[str]
    status: Optional[str]
    status_changed_on: Optional[date]
    installation_status: bool
    latitude: Optional[float]
    longitude: Optional[float]
    location_missing: bool
    location_captured_at: Optional[datetime]
    activation_date: Optional[date] = None
    expiry_date: Optional[date] = None
    days_left: Optional[int] = None
    expiry_synced_at: Optional[datetime] = None
    renewal_note: Optional[str] = None
    renewal_note_at: Optional[datetime] = None
    renewal_note_by: Optional[str] = None
    import_warnings: list[dict] = []
    custom_fields: dict = {}


class RenewalNote(BaseModel):
    note: str = Field(min_length=1, max_length=500)


class CustomerList(BaseModel):
    items: list[CustomerOut]
    total: int


class LocationReading(BaseModel):
    """Sent by the phone. Staff never type these values."""
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    accuracy_m: float = Field(ge=0)
    is_mock: bool = False
    captured_at: Optional[datetime] = None


class InstallComplete(BaseModel):
    location: LocationReading
    pon_id: PonId = None



class LocationOverride(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
