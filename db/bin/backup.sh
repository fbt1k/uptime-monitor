#!/usr/bin/env bash
# Резервное копирование БД мониторинга: pg_dump (custom format), запись в backup_log, ротация старых копий.
# Переменные: DB_NAME (monitor), BACKUP_DIR (~/backups/monitor), KEEP_DAYS (7); подключение - PGHOST/PGUSER/PGPASSWORD или ~/.pgpass
set -uo pipefail
DB=${DB_NAME:-monitor}
DIR=${BACKUP_DIR:-$HOME/backups/monitor}
KEEP_DAYS=${KEEP_DAYS:-7}
PSQL=(psql -X -q -t -A -v ON_ERROR_STOP=1 -d "$DB")

mkdir -p "$DIR"
TS=$(date +%Y%m%d_%H%M%S)
NAME="${DB}_${TS}.dump"
FILE="$DIR/$NAME"
START=$(date +%s)
ERRF=$(mktemp)

ID=$("${PSQL[@]}" -c "INSERT INTO backup_log (started_at, status, file_name) VALUES (now(), 'RUNNING', '$NAME') RETURNING id") || exit 2
echo "$(date '+%F %T') backup start: $NAME (log id $ID)"

if pg_dump -Fc -d "$DB" -f "$FILE" 2>"$ERRF"; then
    SIZE=$(stat -c %s "$FILE")
    DUR=$(( $(date +%s) - START ))
    "${PSQL[@]}" -c "UPDATE backup_log SET finished_at = now(), status = 'OK', size_bytes = $SIZE, duration_seconds = $DUR WHERE id = $ID"
    echo "$(date '+%F %T') backup OK: $SIZE bytes, $DUR s"
    find "$DIR" -name "${DB}_*.dump" -mtime +"$KEEP_DAYS" -print -delete | sed 's/^/rotated: /'
else
    MSG=$(head -c 400 "$ERRF" | tr '\n' ' ' | tr -d "'")
    "${PSQL[@]}" -c "UPDATE backup_log SET finished_at = now(), status = 'FAILED', message = '$MSG' WHERE id = $ID"
    echo "$(date '+%F %T') backup FAILED: $MSG" >&2
    rm -f "$ERRF"
    exit 1
fi
rm -f "$ERRF"
