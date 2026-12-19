\set VERBOSITY terse
\pset null '-'
\echo '=== 8.1 Матрица прав (S - SELECT, I - INSERT, U - UPDATE, D - DELETE) ==='
SELECT c.relname AS object,
       CASE c.relkind WHEN 'r' THEN 'таблица' ELSE 'представление' END AS kind,
       coalesce((SELECT string_agg(x.code, '' ORDER BY x.ord) FROM (VALUES ('SELECT','S',1),('INSERT','I',2),('UPDATE','U',3),('DELETE','D',4)) x(priv, code, ord) WHERE has_table_privilege('monitor_admin',  c.oid, x.priv)), '-') AS admin,
       coalesce((SELECT string_agg(x.code, '' ORDER BY x.ord) FROM (VALUES ('SELECT','S',1),('INSERT','I',2),('UPDATE','U',3),('DELETE','D',4)) x(priv, code, ord) WHERE has_table_privilege('monitor_app',    c.oid, x.priv)), '-') AS app,
       coalesce((SELECT string_agg(x.code, '' ORDER BY x.ord) FROM (VALUES ('SELECT','S',1),('INSERT','I',2),('UPDATE','U',3),('DELETE','D',4)) x(priv, code, ord) WHERE has_table_privilege('monitor_reader', c.oid, x.priv)), '-') AS reader,
       coalesce((SELECT string_agg(x.code, '' ORDER BY x.ord) FROM (VALUES ('SELECT','S',1),('INSERT','I',2),('UPDATE','U',3),('DELETE','D',4)) x(priv, code, ord) WHERE has_table_privilege('monitor_backup', c.oid, x.priv)), '-') AS backup
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
 WHERE n.nspname = 'public' AND c.relkind IN ('r', 'v')
 ORDER BY c.relkind, c.relname;

\echo
\echo '=== 8.2 Роль monitor_reader: читает только через представления и функции ==='
SET ROLE monitor_reader;
\echo '-- прямое чтение таблицы apps (ожидается отказ)'
SELECT * FROM apps;
\echo '-- чтение через представление v_app_status (владелец даёт доступ)'
SELECT id, name, last_status, open_incidents FROM v_app_status ORDER BY id;
\echo '-- представление с security_invoker (права вызывающего, ожидается отказ)'
SELECT * FROM v_checks_invoker LIMIT 1;
\echo '-- функция SECURITY DEFINER'
SELECT app_name, uptime_percent FROM availability_report(now() - interval '7 days', now()) ORDER BY app_id;
\echo '-- запись (ожидается отказ)'
INSERT INTO apps (name, health_url) VALUES ('x', 'http://x.local/h');
RESET ROLE;

\echo
\echo '=== 8.3 Роль monitor_app (служебная учётная запись сервиса) ==='
\echo '-- UPDATE истории проверок (ожидается отказ на уровне прав)'
BEGIN;
SET LOCAL SESSION AUTHORIZATION monitor_app;
UPDATE health_checks SET status = 'UP' WHERE id = 1;
ROLLBACK;
\echo '-- чтение журнала аудита (ожидается отказ)'
BEGIN;
SET LOCAL SESSION AUTHORIZATION monitor_app;
SELECT count(*) FROM audit_log;
ROLLBACK;
\echo '-- изменение apps разрешено, аудит записывается триггером SECURITY DEFINER'
BEGIN;
SET LOCAL SESSION AUTHORIZATION monitor_app;
UPDATE apps SET description = 'изменено службой' WHERE name = 'billing';
RESET SESSION AUTHORIZATION;
SELECT operation, changed_by, new_data->>'description' AS description FROM audit_log;
ROLLBACK;

\echo '=== 8.4 Роль monitor_admin ==='
SET ROLE monitor_admin;
\echo '-- очистка через процедуру (SECURITY DEFINER), прямого DELETE у роли нет'
BEGIN;
CALL purge_old_checks(95, 0);
ROLLBACK;
\echo '-- прямое удаление проверок (ожидается отказ)'
DELETE FROM health_checks WHERE id = 1;
\echo '-- изменение журнала аудита (ожидается отказ)'
UPDATE audit_log SET changed_by = 'x';
RESET ROLE;

\echo
\echo '=== 8.5 Роль monitor_backup ==='
SET ROLE monitor_backup;
SELECT count(*) AS apps_visible FROM apps;
INSERT INTO backup_log (started_at, status, file_name) VALUES (now(), 'OK', 'test.dump') RETURNING id, status;
\echo '-- изменение данных мониторинга (ожидается отказ)'
INSERT INTO apps (name, health_url) VALUES ('y', 'http://y.local/h');
RESET ROLE;
DELETE FROM backup_log WHERE file_name = 'test.dump';
