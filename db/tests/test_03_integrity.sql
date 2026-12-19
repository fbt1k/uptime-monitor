\set VERBOSITY terse
\pset null '(null)'
\echo '=== Внешние ключи и действия при удалении и обновлении родителя ==='
SELECT conrelid::regclass AS child, confrelid::regclass AS parent, conname,
       CASE confdeltype WHEN 'a' THEN 'NO ACTION' WHEN 'r' THEN 'RESTRICT' WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT' END AS on_delete,
       CASE confupdtype WHEN 'a' THEN 'NO ACTION' WHEN 'r' THEN 'RESTRICT' WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT' END AS on_update
  FROM pg_constraint WHERE contype = 'f' ORDER BY conrelid::regclass::text;

\echo
\echo '=== Тест 1: вставка дочерней записи без родителя (ожидается ошибка внешнего ключа) ==='
BEGIN;
INSERT INTO health_checks (app_id, checked_at, status) VALUES (999999, now(), 'UP');
ROLLBACK;

\echo
\echo '=== Тест 2: каскадное удаление приложения (ON DELETE CASCADE) ==='
BEGIN;
INSERT INTO apps (name, health_url) VALUES ('tmp-app', 'http://tmp.local/actuator/health') RETURNING id AS tmp_id \gset
INSERT INTO health_checks (app_id, checked_at, status) VALUES (:tmp_id, now() - interval '1 minute', 'UP'), (:tmp_id, now(), 'UP');
INSERT INTO downtime_periods (app_id, started_at, ended_at, reason) VALUES (:tmp_id, now() - interval '1 hour', now() - interval '50 minutes', 'TIMEOUT');
SELECT (SELECT count(*) FROM health_checks WHERE app_id = :tmp_id) AS checks_before,
       (SELECT count(*) FROM downtime_periods WHERE app_id = :tmp_id) AS periods_before;
DELETE FROM apps WHERE id = :tmp_id;
SELECT (SELECT count(*) FROM health_checks WHERE app_id = :tmp_id) AS checks_after,
       (SELECT count(*) FROM downtime_periods WHERE app_id = :tmp_id) AS periods_after;
ROLLBACK;

\echo
\echo '=== Тест 3: удаление роли, назначенной пользователям (ON DELETE RESTRICT, ожидается ошибка) ==='
BEGIN;
DELETE FROM app_roles WHERE name = 'ADMIN';
ROLLBACK;

\echo
\echo '=== Тест 4: переименование роли каскадно меняет users.role (ON UPDATE CASCADE) ==='
BEGIN;
UPDATE app_roles SET name = 'ADMINISTRATOR' WHERE name = 'ADMIN';
SELECT username, role FROM users ORDER BY username;
ROLLBACK;
SELECT username, role FROM users ORDER BY username;

\echo
\echo '=== Тест 5: недопустимый статус проверки (CHECK, ожидается ошибка) ==='
BEGIN;
INSERT INTO health_checks (app_id, checked_at, status) SELECT id, now(), 'BROKEN' FROM apps LIMIT 1;
ROLLBACK;

\echo
\echo '=== Тест 6: окончание периода раньше начала (CHECK, ожидается ошибка) ==='
BEGIN;
INSERT INTO downtime_periods (app_id, started_at, ended_at, reason)
SELECT id, now(), now() - interval '1 hour', 'TIMEOUT' FROM apps LIMIT 1;
ROLLBACK;

\echo
\echo '=== Тест 7: второй открытый период для одного приложения (уникальный частичный индекс, ожидается ошибка) ==='
BEGIN;
INSERT INTO downtime_periods (app_id, started_at, reason) SELECT id, now(), 'TIMEOUT' FROM apps WHERE name = 'shop-api';
INSERT INTO downtime_periods (app_id, started_at, reason) SELECT id, now(), 'SERVICE_DOWN' FROM apps WHERE name = 'shop-api';
ROLLBACK;

\echo
\echo '=== Тест 8: отрицательное время ответа (CHECK, ожидается ошибка) ==='
BEGIN;
INSERT INTO health_checks (app_id, checked_at, status, response_time_ms) SELECT id, now(), 'UP', -5 FROM apps LIMIT 1;
ROLLBACK;
