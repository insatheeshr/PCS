# Plan summary

**Goal:** one mobile app for PCS staff to look up and maintain customers of BSNL, Airtel, TIC and future
services, replacing the Excel sheets on the Synology NAS.

**Stack:** Flutter (Android first) app, Python API in Docker on the Synology, PostgreSQL. Excel stays as
import and export format. Blue theme (`#185FA5`), logo concept A (signal arcs).

## Screens

Login, Home and dashboard, customer cards, customer details, Field tasks (pending installations and
location needed), Complete installation, Capture location, My profile, Admin panel (staff and roles,
services, card fields, import Excel, export Excel, activity log), Add service, admin dashboard, staff
dashboard. English and Tamil.

## Customer fields

Installation date, Name, Nickname (optional), UserId, Password (encrypted), Plan (optional, up to 6
digits), PON ID (2-10 or 2-10/3-15), Mobile, Email (optional), Address, MAC address, Modem owned by,
Status (Active or DeActive, required), Installation status (yes or no), Location (latitude, longitude).
Every customer belongs to one service.

## Dashboard

Total, Active and Deactive per service, new customers this week and month, installs per month, modem
ownership, and a Needs attention list (no status, no mobile, duplicate mobile, pending installation,
no location). Staff see counts only for their own services.

## Installation and location

Staff confirm installation on site; the phone reads GPS (accuracy 50 m or better, no mock locations).
Imported customers without coordinates are flagged and appear on a Location needed to-do list. Only the
admin can correct a location.

## Phases

1. Database, Excel import, login and roles, customer API and dashboard API.
2. Flutter app: home, cards, details, add, edit, delete, Field tasks.
3. Admin screens, staff profile, service onboarding, Tamil language.
4. Rollout: staff testing, backups, check imported data against the sheets.
