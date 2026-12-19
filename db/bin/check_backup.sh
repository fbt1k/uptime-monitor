#!/usr/bin/env bash
# Мониторинг резервного копирования: код возврата 0 - всё в порядке, 1 - требуется вмешательство.
# Подключается к мониторингу или cron (письмо при ненулевом коде). Переменные: DB_NAME, MAX_AGE_HOURS (26)
set -uo pipefail
DB=${DB_NAME:-monitor}
MAX=${MAX_AGE_HOURS:-26}
ROW=$(psql -X -q -t -A -F '|' -d "$DB" -c "SELECT status, coalesce(file_name,''), to_char(started_at,'YYYY-MM-DD HH24:MI:SS') FROM backup_log ORDER BY id DESC LIMIT 1")
LAST_OK_H=$(psql -X -q -t -A -d "$DB" -c "SELECT coalesce(round(extract(epoch FROM now() - max(finished_at)) / 3600), 9999) FROM backup_log WHERE status = 'OK'")
echo "last attempt: ${ROW:-none}; hours since last successful backup: $LAST_OK_H"
if [ -z "$ROW" ] || [ "${ROW%%|*}" = "FAILED" ] || [ "$LAST_OK_H" -gt "$MAX" ]; then
    echo "ALERT: backup problem (last attempt failed or no OK backup in ${MAX}h)" >&2
    exit 1
fi
echo "backup monitoring: OK"
