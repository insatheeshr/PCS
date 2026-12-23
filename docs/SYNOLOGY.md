# Running PCS on a Synology NAS

This puts the server (database + API) on your Synology so the phones can use it all day.
The mobile app does not change; staff only enter a different server address.

## 0. What you need
- DSM 7.2 or newer with **Container Manager** (older DSM calls it Docker).
- A Synology with an Intel/AMD or 64-bit ARM CPU (most Plus and J-series from about 2015 on). Check in Package Center that Container Manager is offered for your model.
- About 1 GB of free RAM and 2 GB of disk.

## 1. Install Container Manager
Package Center > search "Container Manager" > Install.

## 2. Put the project on the NAS
1. File Station > create the folder `docker/pcs` (on volume1 this is `/volume1/docker/pcs`).
2. On GitHub press **Code > Download ZIP**, unzip it on your Mac, and upload everything inside the `PCS-main` folder to `docker/pcs` (the folder must contain `docker-compose.yml` and `backend/`).
   Do NOT upload `mobile/`, it is not needed on the NAS (it is fine if it is there).

## 3. Create the settings file (.env)
1. On your Mac copy `.env.example` to `.env` and fill in every line:
   - `POSTGRES_PASSWORD`: a long random password (letters and numbers are easiest).
   - `PCS_JWT_SECRET`: a long random string.
   - `PCS_FERNET_KEY`: create a NEW key on your Mac with
     `python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`
     (if that fails: `pip3 install cryptography` first).
   - `PCS_ADMIN_USERNAME` / `PCS_ADMIN_PASSWORD`: your first admin sign-in.
2. **Save the Fernet key in a password manager.** Without it the stored customer passwords can never be read again.
3. Upload `.env` to `docker/pcs` in File Station. (Files starting with a dot may be hidden on the Mac; use Finder > Cmd+Shift+. to show them.)

## 4. Start it
1. Container Manager > **Project** > **Create**.
2. Project name `pcs`, path `/docker/pcs`, source "Use existing docker-compose.yml" > Next > Next > **Done**.
3. The first build takes several minutes. When both `db` and `api` show **Running**, it is up.
4. Test from your Mac browser: `http://<NAS IP>:8000/docs` (find the NAS IP in Control Panel > Network). You should see the API page.

Use a **fixed IP** for the NAS: Control Panel > Network > Network Interface > Edit > "Use manual configuration", or reserve the address in your router.

## 5. Connect the app
In the app > Server settings > enter `http://<NAS IP>:8000` > Test connection > Sign in with the admin from your `.env`.
Then change the admin password, create staff (Admin tab) and import your real Excel sheets (Admin > Import and export Excel).
The test data on your Mac stays on your Mac; the NAS starts empty.

## 6. Install the app on staff phones
On your Mac, in the `mobile` folder:
```
flutter build apk --release
```
The file is `mobile/build/app/outputs/flutter-apk/app-release.apk`. Send it to the phones (WhatsApp, Drive, USB). On each phone allow "Install unknown apps" for the app used to open it, then install.

## 7. Reaching it away from the shop Wi-Fi
Staff on mobile data cannot reach `192.168.x.x`. Pick one:
- **Wi-Fi only** (simplest): the phones only work inside the shop. Fine to start with.
- **Tailscale** (safe, free for small teams): install the Tailscale package on the NAS and the app on each phone; use the NAS's Tailscale address in the app. No router changes.
- **Public HTTPS**: Control Panel > External Access > DDNS (free `yourname.synology.me`), Security > Certificate > Let's Encrypt, Login Portal > Advanced > Reverse Proxy (source HTTPS 443 > destination `localhost:8000`), then forward port 443 on your router to the NAS. Use `https://yourname.synology.me` in the app. Do this only after step 8, and never forward port 8000 itself.

## 8. Backups (important)
`scripts/backup.sh` saves a compressed copy of the database into `docker/pcs/backups` and keeps 30 days.
DSM > Control Panel > **Task Scheduler** > Create > Scheduled Task > User-defined script:
- User: `root`, schedule: every day at 2:00 am.
- Command: `cd /volume1/docker/pcs && sh scripts/backup.sh`
Then add `docker/pcs/backups` and your `.env` copy to Hyperbackup or copy it to a USB drive or cloud now and then. A backup that lives only on the same NAS does not protect you from the NAS failing.

To restore (this replaces the current data):
```
cd /volume1/docker/pcs
gunzip -c backups/pcs_YYYYMMDD_HHMM.sql.gz | docker compose exec -T db psql -U <POSTGRES_USER> -d <POSTGRES_DB>
```

## 9. Updating later
Upload the new `backend` folder to the NAS, then Container Manager > Project > pcs > **Action > Build** (or Stop then Start). Your data in `pgdata` is kept.

## Troubleshooting
- Project fails to build: open Project > pcs > Log and send me the text.
- `/docs` does not open: check the DSM firewall (Control Panel > Security > Firewall) allows port 8000 from your LAN.
- Cannot sign in as admin: the admin is created only the first time. To reset, see the README.
