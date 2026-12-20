#!/usr/bin/env bash
# Проверка миграций на КОПИИ базы (глава 5): состояние учебной практики (V1) -> копия -> применение V2-V6 -> сравнение данных.
# Рабочая БД не затрагивается. Нужны права на создание БД: sudo -u postgres psql -c "ALTER ROLE monitor CREATEDB"
# Запуск из корня проекта: PGHOST=localhost PGUSER=monitor PGPASSWORD=monitor ./db/bin/migration_check_on_copy.sh
set -uo pipefail
cd "$(dirname "$0")/../.."
MIG=src/main/resources/db/migration
OLD=monitor_v1_sample      # «боевая» БД до миграций (состояние учебной практики)
COPY=monitor_migtest       # копия, на которой проверяются миграции
P() { psql -X -q -t -A -v ON_ERROR_STOP=1 "$@"; }

echo "== 1. БД в состоянии учебной практики (V1) с тестовыми данными"
dropdb --if-exists $COPY; dropdb --if-exists $OLD; createdb $OLD || exit 2
P -d $OLD -f $MIG/V1__baseline.sql
P -d $OLD <<'SQL'
INSERT INTO users (username, password_hash, role) VALUES ('admin', 'hash-a', 'ADMIN'), ('user', 'hash-u', 'USER');
INSERT INTO apps (name, health_url) VALUES ('legacy-1', 'http://l1.local/actuator/health'), ('legacy-2', 'http://l2.local/actuator/health');
INSERT INTO health_checks (app_id, checked_at, status, response_time_ms)
  SELECT a.id, now() - make_interval(mins => g), 'UP', 3 FROM apps a, generate_series(1, 5000) g;
INSERT INTO downtime_periods (app_id, started_at, ended_at, reason)
  SELECT id, now() - interval '2 hours', now() - interval '1 hour', 'TIMEOUT' FROM apps;
SQL

echo "== 2. Копия базы (CREATE DATABASE ... TEMPLATE)"
createdb -T $OLD $COPY || exit 2

echo "== 3. Применение миграций V2-V6 к копии"
for f in $MIG/V[2-6]__*.sql; do
  if P -d $COPY -f "$f" >/dev/null; then echo "   $(basename $f): OK"; else echo "   $(basename $f): FAILED"; FAIL=1; fi
done

echo "== 4. Сравнение данных до и после"
printf '%-18s %10s %10s  %s\n' table before after status
FAIL=${FAIL:-0}
for T in apps health_checks downtime_periods users; do
  A=$(P -d $OLD -c "SELECT count(*) FROM $T"); B=$(P -d $COPY -c "SELECT count(*) FROM $T")
  S=OK; [ "$A" = "$B" ] || { S=MISMATCH; FAIL=1; }
  printf '%-18s %10s %10s  %s\n' $T "$A" "$B" $S
done
echo "== 5. Проверка новых объектов в копии"
P -d $COPY -F ' | ' -c "SELECT 'таблиц: ' || count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE'" \
                   -c "SELECT 'ограничений CHECK: ' || count(*) FROM pg_constraint WHERE contype='c' AND connamespace='public'::regnamespace" \
                   -c "SELECT 'триггеров: ' || count(*) FROM pg_trigger WHERE NOT tgisinternal" \
                   -c "SELECT 'функции uptime_percent (legacy-1, 30 сут): ' || coalesce(uptime_percent((SELECT id FROM apps WHERE name='legacy-1'), now() - interval '30 days', now())::text, 'нет данных')"
echo "== 6. Очистка"
dropdb $COPY; dropdb $OLD
[ $FAIL -eq 0 ] && echo "MIGRATION CHECK: PASSED" || { echo "MIGRATION CHECK: FAILED" >&2; exit 1; }
