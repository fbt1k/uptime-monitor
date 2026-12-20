#!/usr/bin/env bash
# Полный прогон в ОТДЕЛЬНОЙ демо-БД (по умолчанию monitor_demo): рабочая БД monitor не затрагивается.
# Создаёт БД, применяет миграции V1-V6, заливает демо-данные, запускает все тесты. Результаты - db/results/*.txt
# Требуется PostgreSQL 15+ и sudo -u postgres. Запуск из корня проекта: ./db/run_all.sh
set -uo pipefail
cd "$(dirname "$0")"
HERE=$(pwd)
MIG="$HERE/../src/main/resources/db/migration"
DB=${DEMO_DB:-monitor_demo}
export DB_NAME=$DB PGPASSWORD=monitor PGHOST=localhost PGUSER=monitor
# команды суперпользователя; файлы подаются через stdin, чтобы postgres не нуждался в доступе к домашней папке
pgsu() { if command -v sudo >/dev/null 2>&1; then sudo -u postgres env -u PGUSER -u PGPASSWORD -u PGHOST "$@"
         else su postgres -c "$(printf '%q ' env -u PGUSER -u PGPASSWORD -u PGHOST "$@")"; fi; }
mkdir -p results

echo "[1/6] демо-БД $DB и роли"
pgsu psql -X -q -c "DROP DATABASE IF EXISTS $DB" -c "DROP DATABASE IF EXISTS ${DB}_restore_test" 2>/dev/null
pgsu psql -X -q -c "DO \$\$ BEGIN IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='monitor') THEN CREATE ROLE monitor LOGIN PASSWORD 'monitor'; END IF; END \$\$" \
          -c "CREATE DATABASE $DB OWNER monitor"
pgsu psql -X -q -v ON_ERROR_STOP=1 -d "$DB" < admin/00_roles.sql
pgsu psql -X -q -v ON_ERROR_STOP=1 -d "$DB" < admin/01_base_user.sql
pgsu psql -X -q -v ON_ERROR_STOP=1 -d "$DB" < admin/02_base_admin.sql

echo "[2/6] миграции"
for f in "$MIG"/V*.sql; do echo "  $(basename "$f")"; psql -X -q -d "$DB" -v ON_ERROR_STOP=1 -f "$f" || exit 1; done

echo "[3/6] демонстрационные данные"
psql -X -q -d "$DB" -f tests/seed_demo.sql

echo "[4/6] тесты глав 3, 4, 7"
psql -X -d "$DB" -f tests/test_03_integrity.sql            > results/test_03_integrity.txt 2>&1
psql -X -d "$DB" -f tests/test_04_dml_tx_explain.sql       > results/test_04_dml_tx_explain.txt 2>&1
bash bin/concurrency_demo.sh                                > results/concurrency_demo.txt 2>&1
psql -X -d "$DB" -f tests/test_07_procedures_triggers.sql  > results/test_07_procedures_triggers.txt 2>&1

echo "[5/6] тесты глав 8, 10 (суперпользователь) и учётная запись Base"
pgsu psql -X -d "$DB" < tests/test_08_privileges.sql > results/test_08_privileges.txt 2>&1
pgsu psql -X -d "$DB" < tests/test_10_security.sql   > results/test_10_security.txt 2>&1
{
echo "-- подключение под base_user: представления доступны"
PGUSER=base_user PGPASSWORD=base_demo_change_me psql -X -d "$DB" -c "SELECT id, name, last_status, open_incidents FROM v_app_status ORDER BY id" -c "SELECT app_name, started_at::date AS day, reason FROM v_downtimes ORDER BY started_at DESC LIMIT 3" -c "SELECT * FROM availability_report(now() - interval '30 days', now())"
echo "-- прямой доступ к таблице и запись запрещены"
PGUSER=base_user PGPASSWORD=base_demo_change_me psql -X -d "$DB" -c "SELECT * FROM apps LIMIT 1" -c "DELETE FROM downtime_periods"
} > results/base_user_check.txt 2>&1

PGUSER=base_admin PGPASSWORD=base_admin_change_me psql -X -d "$DB" -f tests/test_01_base_admin.sql > results/test_01_base_admin.txt 2>&1

echo "[6/6] резервное копирование (глава 9)"
BK=$(mktemp -d); RO=$(mktemp -d); chmod 777 "$BK"; chmod 555 "$RO"
{
echo '### 1. Резервное копирование';           pgsu env DB_NAME=$DB BACKUP_DIR=$BK bash -s < bin/backup.sh
echo; echo '### 2. Журнал backup_log';          pgsu psql -X -d "$DB" -c "select id, status, file_name, size_bytes, duration_seconds from backup_log order by id"
echo '### 3. Тест восстановления';             pgsu env DB_NAME=$DB BACKUP_DIR=$BK bash -s < bin/restore_test.sh
echo; echo '### 4. Мониторинг (успешная копия)'; pgsu env DB_NAME=$DB bash -s < bin/check_backup.sh; echo "exit code: $?"
echo; echo '### 5. Имитация сбоя: каталог без прав записи'; pgsu env DB_NAME=$DB BACKUP_DIR=$RO bash -s < bin/backup.sh; echo "exit code: $?"
echo; pgsu psql -X -d "$DB" -c "select id, status, file_name, left(message, 90) as message from backup_log order by id"
echo '### 6. Мониторинг после сбоя';            pgsu env DB_NAME=$DB bash -s < bin/check_backup.sh; echo "exit code: $?"
} > results/backup_restore.txt 2>&1
pgsu psql -X -q -d "$DB" -c "DELETE FROM backup_log"
chmod 755 "$RO"; rm -rf "$BK" "$RO"
echo "готово: db/results/ (демо-БД $DB)"
