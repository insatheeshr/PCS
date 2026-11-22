# PCS Customer Manager

Mobile app and API for PCS, an internet-service franchise (BSNL, Airtel, TIC and future providers),
to manage about 350+ customers: login with roles, customer cards and details, search, installation
tracking with automatic GPS capture, an admin dashboard, and Excel import and export.

## Status

| Phase | Scope | State |
|---|---|---|
| 1 | Database, Excel import, login and roles, customer API, dashboard API | Code written. Core rules (28 unit tests) pass. API not yet run against PostgreSQL |
| 2 | Flutter Android app: home, cards, details, add, edit, delete, Field tasks | Not started (see `mobile/README.md`) |
| 3 | Admin screens, staff profile, service onboarding, Tamil language | Not started |
| 4 | Rollout: staff testing, backups, data check | Not started |

## Layout

```
backend/            Python API (FastAPI + SQLAlchemy + PostgreSQL)
  app/core/         Field rules, Excel importer, security (no framework code; unit tested)
  app/routers/      auth, users, services, customers, dashboard, imports and export
  tests/            Unit tests (python -m unittest)
mobile/             Flutter app (phase 2)
docs/PLAN.md        Agreed plan, fields and rules
docker-compose.yml  PostgreSQL + API, meant for the Synology Container Manager
```

## Run it

1. `cp .env.example .env` and change every value. Create the encryption key:
   `python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`
   Keep a copy of the key somewhere safe. Without it stored customer passwords cannot be read.
2. `docker compose up -d --build`
3. Open `http://<host>:8000/docs` for the interactive API.
4. Sign in with `PCS_ADMIN_USERNAME` and `PCS_ADMIN_PASSWORD` (`POST /api/auth/login`). The first
   admin must change the password. BSNL, Airtel and TIC are created as services on first start.
5. Import a sheet: `POST /api/imports/preview` to check it, then `POST /api/imports/commit`.

## Run the unit tests

```
cd backend
python3 -m unittest discover -s tests -t .
```

## Roles

| Role | Access |
|---|---|
| admin | Everything: users, services, import and export, location corrections, undo installation, delete |
| manager | All services; add and edit customers; sees customer passwords; no user management |
| staff | Only assigned services; add and edit customers; installation and location capture; cannot see customer passwords or delete |
| viewer | Read-only, assigned services |

Users edit their own name, mobile, email, language and password (`/api/me`). The admin can only reset a
staff password to a temporary one, never read it: login passwords are stored as one-way hashes.
Customers' internet passwords are different. They are stored encrypted, shown only to admin and manager,
and every view is written to the audit log.

## Field rules

- Installation date: `YYYY-MM-DD`. Set to today when the installation is completed.
- Status: Active or DeActive. A blank status is flagged on import and in the dashboard.
- Nickname and email: optional. Plan: optional whole number up to 6 digits.
- PON ID: `2-10`, or `2-10/3-15` when the device is on two PONs.
- Location: latitude and longitude sent by the phone's GPS. Never typed by staff.
- Installation status: yes or no. New customers start as pending; imported customers that have an
  installation date are imported as installed.

## Excel import

The importer reads the first sheet. Column names are matched loosely (`Inst_date`, `cust_name`,
`nick_name`, `user_id`, `pon_id`, `mob_numb`, `device_owned_by`, `geo_location` and so on). Text dates are
read month-first (`11-14-24`). Real Excel dates whose day is 12 or less are flagged as possibly day/month
swapped; pass `swap_ambiguous_dates=true` to apply the suggested swap. `6,11` becomes `6-11`; other
invalid PON IDs are flagged. Rows with warnings are imported and flagged; rows without a name or UserId,
or with a repeated UserId, are skipped.

## Decisions to confirm

- Staff cannot see customer internet passwords (`CAN_REVEAL_PASSWORD` in `backend/app/deps.py`).
- Managers cannot delete customers (set `PCS_ALLOW_MANAGER_DELETE=true` to allow it).
- GPS must be accurate to 50 m or better (`PCS_MIN_GPS_ACCURACY_M`) and not a mock location.
