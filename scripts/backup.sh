#!/bin/bash
# NexaDesk Automated PostgreSQL Backup Script
# Usage: ./scripts/backup.sh
# Recommended: add to crontab for daily backups
#   0 2 * * * /path/to/scripts/backup.sh >> /var/log/nexadesk-backup.log 2>&1

set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-/var/backups/nexadesk}"
DB_HOST="${POSTGRES_HOST:-localhost}"
DB_PORT="${POSTGRES_PORT:-15432}"
DB_NAME="${POSTGRES_DB:-chatwoot_production}"
DB_USER="${POSTGRES_USERNAME:-postgres}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-30}"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/nexadesk_${TIMESTAMP}.sql.gz"

mkdir -p "${BACKUP_DIR}"

echo "[$(date)] Starting NexaDesk database backup..."

PGPASSWORD="${POSTGRES_PASSWORD:-}" pg_dump \
  -h "${DB_HOST}" \
  -p "${DB_PORT}" \
  -U "${DB_USER}" \
  -d "${DB_NAME}" \
  --no-owner \
  --no-privileges \
  | gzip > "${BACKUP_FILE}"

BACKUP_SIZE=$(du -h "${BACKUP_FILE}" | cut -f1)
echo "[$(date)] Backup completed: ${BACKUP_FILE} (${BACKUP_SIZE})"

# Remove backups older than retention period
DELETED=$(find "${BACKUP_DIR}" -name "nexadesk_*.sql.gz" -mtime +${RETENTION_DAYS} -delete -print | wc -l)
echo "[$(date)] Cleaned up ${DELETED} old backup(s) (retention: ${RETENTION_DAYS} days)"

echo "[$(date)] Backup process finished."
