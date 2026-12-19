\set VERBOSITY terse
\pset null '(null)'
\echo '=== 7.1 Функции и процедура ==='
\echo '-- uptime_percent: доступность shop-api за 30 суток'
SELECT a.name, uptime_percent(a.id, now() - interval '30 days', now()) AS uptime_30d FROM apps a WHERE a.name = 'shop-api';

\echo '-- проверка: тот же расчёт обычным запросом (должен совпасть)'
WITH w AS (SELECT a.id, now() - interval '30 days' AS s, now() AS e FROM apps a WHERE a.name = 'shop-api')
SELECT round((floor(extract(epoch FROM (w.e - w.s))) - COALESCE(sum(floor(extract(epoch FROM
         (LEAST(COALESCE(d.ended_at, w.e), w.e) - GREATEST(d.started_at, w.s))))), 0))
       / floor(extract(epoch FROM (w.e - w.s))) * 100, 3) AS uptime_30d_manual
  FROM w LEFT JOIN downtime_periods d ON d.app_id = w.id AND d.started_at < w.e AND (d.ended_at IS NULL OR d.ended_at > w.s)
 GROUP BY w.s, w.e;

\echo '-- availability_report: сводный отчёт по всем приложениям'
SELECT * FROM availability_report(now() - interval '30 days', now());

\echo '-- обработка ошибок: from не меньше to'
SELECT uptime_percent(id, now(), now() - interval '1 day') FROM apps LIMIT 1;
\echo '-- обработка ошибок: приложение не найдено'
SELECT uptime_percent(999999, now() - interval '1 day', now());

\echo
\echo '-- процедура purge_old_checks: удаление проверок старше 90 суток (в транзакции с откатом)'
BEGIN;
SELECT count(*) AS checks_before FROM health_checks;
CALL purge_old_checks(90, 0);
SELECT count(*) AS checks_after FROM health_checks;
SELECT operation, new_data FROM audit_log WHERE operation = 'PURGE';
ROLLBACK;
\echo '-- процедура: недопустимый параметр'
CALL purge_old_checks(0, 0);

\echo
\echo '=== 7.2 Триггеры ==='
\echo '-- Триггер аудита apps: INSERT, UPDATE бизнес-поля, UPDATE денормализованного поля, DELETE'
BEGIN;
INSERT INTO apps (name, health_url) VALUES ('audit-demo', 'http://audit.local/actuator/health');
UPDATE apps SET description = 'изменено' WHERE name = 'audit-demo';
UPDATE apps SET last_status = 'UP' WHERE name = 'audit-demo';      -- в журнал не попадает (условие WHEN)
DELETE FROM apps WHERE name = 'audit-demo';
SELECT operation, row_id, old_data->>'description' AS old_description, new_data->>'description' AS new_description, changed_by
  FROM audit_log ORDER BY id;
ROLLBACK;

\echo '-- Триггер денормализации: вставка проверки обновляет apps.last_status'
BEGIN;
SELECT name, last_status FROM apps WHERE name = 'billing';
INSERT INTO health_checks (app_id, checked_at, status, failure_reason) SELECT id, now(), 'UNREACHABLE', 'TIMEOUT' FROM apps WHERE name = 'billing';
SELECT name, last_status, last_checked_at::time(0) AS last_checked FROM apps WHERE name = 'billing';
ROLLBACK;

\echo '-- Триггер неизменяемости: UPDATE истории проверок запрещён (ожидается ошибка)'
UPDATE health_checks SET status = 'UP' WHERE id = (SELECT min(id) FROM health_checks);
\echo '-- DELETE истории разрешён (нужен для очистки)'
BEGIN;
DELETE FROM health_checks WHERE id = (SELECT min(id) FROM health_checks);
ROLLBACK;

\echo
\echo '-- Список триггеров'
SELECT event_object_table AS table_name, trigger_name, event_manipulation AS event, action_timing AS timing
  FROM information_schema.triggers WHERE trigger_schema = 'public' ORDER BY 1, 2;
