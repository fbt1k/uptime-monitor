# db - серверная часть БД (производственная практика ПМ.11)

PostgreSQL 15+ (проверено на 16). Скрипты продолжают схему учебной практики (`schema.sql`).

## Состав

| Путь | Назначение | Глава отчёта |
|---|---|---|
| `../src/main/resources/db/migration/V1__baseline.sql` | схема учебной практики без изменений (миграции лежат в ресурсах приложения, Flyway применяет их при старте) | 3, 5 |
| `../src/main/resources/db/migration/V2__alter_tables.sql` | ALTER TABLE: новые столбцы, CHECK, частичный уникальный индекс | 5.1 |
| `../src/main/resources/db/migration/V3__new_tables.sql` | справочник ролей, `audit_log`, `backup_log`, внешний ключ `users.role` | 3.2, 5.2 |
| `../src/main/resources/db/migration/V4__functions_triggers.sql` | функции `uptime_percent`, `availability_report`, процедура `purge_old_checks`, 5 триггеров | 7 |
| `../src/main/resources/db/migration/V5__grants_views.sql` | GRANT/REVOKE, представления | 8 |
| `../src/main/resources/db/migration/V6__pgcrypto_secrets.sql` | шифрование поля `apps.auth_secret_enc` | 10.1 |
| `admin/00_roles.sql` | групповые роли (выполняется суперпользователем) | 8.1 |
| `admin/01_base_user.sql`, `02_base_admin.sql` | учётные записи для LibreOffice Base: чтение и администрирование | 1 |
| `tests/test_01_base_admin.sql` | проверки ввода (ограничения БД) под base_admin | 1 |
| `bin/migration_check_on_copy.sh` | проверка миграций на копии БД | 5 |
| `docs/schema.dbml`, `er_full.png`, `logical_model.png`, `normalization.md`, `compare_up_pp.md`, `data_dictionary.md` | CASE: физическая и логическая схемы, нормализация, сравнение с УП, словарь данных | 6, Б |
| `tests/seed_demo.sql` | демо-данные: 3 приложения, 432 тысячи проверок | 4.3 |
| `tests/test_03_integrity.sql` | связи, ссылочная целостность | 3 |
| `tests/test_04_dml_tx_explain.sql` | INSERT/UPDATE/DELETE/MERGE, транзакции, EXPLAIN ANALYZE | 4 |
| `tests/test_07_procedures_triggers.sql` | функции, процедура, триггеры | 7 |
| `tests/test_08_privileges.sql` | матрица прав, проверка ролей | 8 |
| `tests/test_10_security.sql` | bcrypt, pgcrypto, SQL-инъекции | 10 |
| `bin/concurrency_demo.sh` | конкурентный доступ, уровни изоляции | 4.2 |
| `bin/backup.sh`, `restore_test.sh`, `check_backup.sh`, `crontab.example` | резервное копирование, тест восстановления, мониторинг | 9 |
| `results/*.txt` | вывод прогона (эталон для сравнения со своими запусками) | |

## Быстрый запуск (всё с нуля, демо-БД)

```bash
./db/run_all.sh          # нужен sudo -u postgres; создаёт демо-БД monitor_demo
```

## Применение к рабочей БД

```bash
sudo -u postgres psql -d monitor -f db/admin/00_roles.sql
for f in src/main/resources/db/migration/V*.sql; do psql -h localhost -U monitor -d monitor -v ON_ERROR_STOP=1 -f $f; done
```

Роли создаёт суперпользователь, миграции выполняет владелец БД. Пароли и ключ шифрования в скриптах не хранятся:
ключ `monitor.secret_key` передаётся параметром сеанса (`SET monitor.secret_key = '...'`).
