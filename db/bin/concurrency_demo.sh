#!/usr/bin/env bash
# Демонстрация конкурентного доступа (глава 4.2): cron-поток и API одновременно пытаются открыть период недоступности.
# Использование: DB_NAME=monitor ./concurrency_demo.sh   (подключение через PGHOST/PGUSER/PGPASSWORD)
set -u
DB=${DB_NAME:-monitor}
Q() { psql -X -q -t -A -d "$DB" "$@"; }
T=$(mktemp -d)
APP=$(Q -c "SELECT id FROM apps WHERE name='shop-api'")
clean() { Q -c "DELETE FROM downtime_periods WHERE app_id=$APP AND ended_at IS NULL" >/dev/null; }
clean

echo "=== Сценарий 1: два сеанса открывают период для одного приложения (id=$APP), уникальный индекс uq_downtime_open ==="
( Q -c "BEGIN" -c "SELECT 'A: INSERT выполнен (транзакция открыта) ' || clock_timestamp()::time(3)" \
     -c "INSERT INTO downtime_periods(app_id, started_at, reason) VALUES ($APP, now(), 'TIMEOUT')" \
     -c "SELECT pg_sleep(3)" -c "COMMIT" -c "SELECT 'A: COMMIT ' || clock_timestamp()::time(3)" ) > $T/a.txt 2>&1 &
sleep 1
( Q -c "SELECT 'B: старт INSERT ' || clock_timestamp()::time(3)" \
     -c "INSERT INTO downtime_periods(app_id, started_at, reason) VALUES ($APP, now(), 'SERVICE_DOWN')" ) > $T/b.txt 2>&1
echo "B: INSERT завершён (ошибка) $(Q -c "SELECT clock_timestamp()::time(3)")" >> $T/b.txt
wait
grep -h . $T/a.txt | grep -v '^$' | grep -E "^A:"; grep -h . $T/b.txt
echo "Открытых периодов у приложения: $(Q -c "SELECT count(*) FROM downtime_periods WHERE app_id=$APP AND ended_at IS NULL")"
clean

echo
echo "=== Сценарий 2: тот же конфликт, вставка с ON CONFLICT DO NOTHING (ошибки нет) ==="
( Q -c "BEGIN" -c "INSERT INTO downtime_periods(app_id, started_at, reason) VALUES ($APP, now(), 'TIMEOUT')" \
     -c "SELECT pg_sleep(3)" -c "COMMIT" ) >/dev/null 2>&1 &
sleep 1
echo "B: вставлено строк: $(Q -c "WITH ins AS (INSERT INTO downtime_periods(app_id, started_at, reason) VALUES ($APP, now(), 'SERVICE_DOWN') ON CONFLICT (app_id) WHERE ended_at IS NULL DO NOTHING RETURNING 1) SELECT count(*) FROM ins")"
wait
echo "Открытых периодов у приложения: $(Q -c "SELECT count(*) FROM downtime_periods WHERE app_id=$APP AND ended_at IS NULL")"
clean

echo
echo "=== Сценарий 3: REPEATABLE READ (снимок данных не меняется внутри транзакции) ==="
( Q -c "BEGIN ISOLATION LEVEL REPEATABLE READ" -c "SELECT 'A: проверок до вставки B: ' || count(*) FROM health_checks WHERE app_id=$APP" \
     -c "SELECT pg_sleep(3)" -c "SELECT 'A: проверок после COMMIT сеанса B (внутри транзакции A): ' || count(*) FROM health_checks WHERE app_id=$APP" \
     -c "COMMIT" -c "SELECT 'A: после COMMIT транзакции A: ' || count(*) FROM health_checks WHERE app_id=$APP" ) 2>&1 | grep -E "^A:" > $T/c.txt &
sleep 1
Q -c "INSERT INTO health_checks(app_id, checked_at, status) VALUES ($APP, now(), 'UP')" >/dev/null
echo "B: INSERT выполнен и зафиксирован"
wait
cat $T/c.txt
Q -c "DELETE FROM health_checks WHERE id = (SELECT max(id) FROM health_checks WHERE app_id=$APP)" >/dev/null
rm -rf $T
