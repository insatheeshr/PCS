#!/bin/sh
# Nightly backup of the PCS database. Run from the project folder (where docker-compose.yml is).
# Keeps the last 30 daily backups in ./backups
set -e
cd "$(dirname "$0")/.."
mkdir -p backups
STAMP=$(date +%Y%m%d_%H%M)
# shellcheck disable=SC1091
. ./.env
docker compose exec -T db pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists | gzip > "backups/pcs_$STAMP.sql.gz"
# delete backups older than 30 days
find backups -name 'pcs_*.sql.gz' -mtime +30 -delete
echo "Backup saved: backups/pcs_$STAMP.sql.gz"
