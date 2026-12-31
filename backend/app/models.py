from __future__ import annotations

from datetime import date, datetime, timezone
from typing import Optional

from sqlalchemy import (JSON, Boolean, Column, Date, DateTime, Float, ForeignKey, Integer, String,
                        Table, Text, UniqueConstraint)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    pass


user_services = Table(
    "user_services", Base.metadata,
    Column("user_id", ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
    Column("service_id", ForeignKey("services.id", ondelete="CASCADE"), primary_key=True),
)

ROLES = ("admin", "manager", "staff", "viewer")
DEFAULT_CARD_FIELDS = ["name", "nickname", "mobile", "plan"]


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    username: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    full_name: Mapped[str] = mapped_column(String(120))
    mobile: Mapped[Optional[str]] = mapped_column(String(20))
    email: Mapped[Optional[str]] = mapped_column(String(200))
    role: Mapped[str] = mapped_column(String(16), default="staff")
    password_hash: Mapped[str] = mapped_column(String(300))
    must_change_password: Mapped[bool] = mapped_column(Boolean, default=False)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    language: Mapped[str] = mapped_column(String(5), default="en")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    services: Mapped[list["Service"]] = relationship(secondary=user_services, back_populates="users")


class Service(Base):
    __tablename__ = "services"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80), unique=True)
    color: Mapped[str] = mapped_column(String(9), default="#185FA5")
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    card_fields: Mapped[list] = mapped_column(JSON, default=lambda: list(DEFAULT_CARD_FIELDS))
    extra_fields: Mapped[list] = mapped_column(JSON, default=list)  # names of admin-added fields
    billing_type: Mapped[str] = mapped_column(String(10), default="postpaid")  # prepaid | postpaid
    renewal_url: Mapped[Optional[str]] = mapped_column(String(300))  # provider portal for renewals
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    users: Mapped[list[User]] = relationship(secondary=user_services, back_populates="services")


class Customer(Base):
    __tablename__ = "customers"
    __table_args__ = (UniqueConstraint("service_id", "isp_user_id", name="uq_customer_service_userid"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    service_id: Mapped[int] = mapped_column(ForeignKey("services.id"), index=True)
    install_date: Mapped[Optional[date]] = mapped_column(Date)
    name: Mapped[str] = mapped_column(String(200), index=True)
    nickname: Mapped[Optional[str]] = mapped_column(String(120))
    isp_user_id: Mapped[str] = mapped_column(String(120))
    password_enc: Mapped[Optional[str]] = mapped_column(Text)
    plan: Mapped[Optional[int]] = mapped_column(Integer)
    plan_type: Mapped[Optional[str]] = mapped_column(String(10))  # monthly | quarterly | halfyearly | yearly | NULL
    pon_id: Mapped[Optional[str]] = mapped_column(String(40))
    mobile: Mapped[Optional[str]] = mapped_column(String(30), index=True)
    email: Mapped[Optional[str]] = mapped_column(String(200))
    address: Mapped[Optional[str]] = mapped_column(Text)
    mac: Mapped[Optional[str]] = mapped_column(String(40))
    device_owned_by: Mapped[Optional[str]] = mapped_column(String(60))
    status: Mapped[Optional[str]] = mapped_column(String(10), index=True)  # Active | DeActive | NULL
    status_changed_on: Mapped[Optional[date]] = mapped_column(Date)
    installation_status: Mapped[bool] = mapped_column(Boolean, default=False, index=True)
    installed_by_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id"))
    latitude: Mapped[Optional[float]] = mapped_column(Float)
    longitude: Mapped[Optional[float]] = mapped_column(Float)
    location_accuracy_m: Mapped[Optional[float]] = mapped_column(Float)
    location_captured_by_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id"))
    location_captured_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    activation_date: Mapped[Optional[date]] = mapped_column(Date)
    expiry_date: Mapped[Optional[date]] = mapped_column(Date, index=True)
    expiry_synced_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    renewal_note: Mapped[Optional[str]] = mapped_column(Text)
    renewal_note_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True))
    renewal_note_by_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id"))
    extra: Mapped[dict] = mapped_column(JSON, default=dict)  # custom fields + import warnings
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)
    updated_by_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id"))
    service: Mapped[Service] = relationship()
    renewal_note_by: Mapped[Optional[User]] = relationship(foreign_keys=[renewal_note_by_id])


class AuditLog(Base):
    __tablename__ = "audit_log"
    id: Mapped[int] = mapped_column(primary_key=True)
    at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)
    user_id: Mapped[Optional[int]] = mapped_column(ForeignKey("users.id"))
    action: Mapped[str] = mapped_column(String(60), index=True)
    entity: Mapped[str] = mapped_column(String(40))
    entity_id: Mapped[Optional[int]] = mapped_column(Integer)
    detail: Mapped[dict] = mapped_column(JSON, default=dict)
