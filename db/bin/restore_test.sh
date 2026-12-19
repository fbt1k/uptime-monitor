#!/usr/bin/env bash
# Тестовое восстановление последней копии в отдельную БД и проверка целостности (сравнение числа строк).
# Переменные: DB_NAME (monitor), BACKUP_DIR (~/backups/monitor)
set -uo pipefail
DB=${DB_NAME:-monitor}
DIR=${BACKUP_DIR:-$HOME/backups/monitor}
RESTORE_DB="${DB}_restore_test"
FILE=$(ls -1t "$DIR"/${DB}_*.dump 2>/dev/null | head -1)
[ -n "$FILE" ] || { echo "no backup files in $DIR" >&2; exit 2; }
echo "restore from: $FILE"

dropdb --if-exists "$RESTORE_DB" && createdb "$RESTORE_DB" || exit 2
pg_restore --no-owner -d "$RESTORE_DB" "$FILE" || { echo "pg_restore reported errors" >&2; }

FAIL=0
printf '%-20s %12s %12s  %s\n' table original restored status
for T in apps health_checks downtime_periods users app_roles audit_log backup_log; do
    A=$(psql -X -q -t -A -d "$DB" -c "SELECT count(*) FROM $T")
    B=$(psql -X -q -t -A -d "$RESTORE_DB" -c "SELECT count(*) FROM $T")
    S=OK; [ "$A" = "$B" ] || { S=MISMATCH; FAIL=1; }
    printf '%-20s %12s %12s  %s\n' "$T" "$A" "$B" "$S"
done
echo "functions restored: $(psql -X -q -t -A -d "$RESTORE_DB" -c "SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('uptime_percent','availability_report','purge_old_checks')")/3"
echo "triggers restored:  $(psql -X -q -t -A -d "$RESTORE_DB" -c "SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal")/5"
dropdb "$RESTORE_DB"
[ $FAIL -eq 0 ] && echo "RESTORE TEST: PASSED" || { echo "RESTORE TEST: FAILED" >&2; exit 1; }
