\set VERBOSITY terse
\pset null '(null)'
\echo '=== 4.1 DML ==='
BEGIN;
\echo '-- INSERT ... RETURNING'
INSERT INTO apps (name, health_url, description) VALUES ('demo-app', 'http://demo.local/actuator/health', 'Демонстрационное приложение') RETURNING id, name, enabled;

\echo '-- UPDATE с подзапросом: отключить приложения без проверок за последние 7 суток'
UPDATE apps SET enabled = FALSE
 WHERE NOT EXISTS (SELECT 1 FROM health_checks h WHERE h.app_id = apps.id AND h.checked_at > now() - interval '7 days')
RETURNING name, enabled;

\echo '-- UPDATE ... FROM (соединение): уточнить причину самых коротких инцидентов приложения shop-api'
UPDATE downtime_periods d SET reason = 'HTTP_5XX'
  FROM apps a
 WHERE d.app_id = a.id AND a.name = 'shop-api' AND d.ended_at - d.started_at <= interval '3 minutes';

\echo '-- DELETE ... USING: удалить закрытые периоды billing старше 90 суток'
DELETE FROM downtime_periods d USING apps a
 WHERE d.app_id = a.id AND a.name = 'billing' AND d.ended_at < now() - interval '90 days';

\echo '-- MERGE (PostgreSQL 15+): обновить существующее и добавить новое приложение'
MERGE INTO apps t
USING (VALUES ('shop-api', 'http://shop.example.local:8080/actuator/health', 'Интернет-магазин (обновлено)'),
              ('new-app',  'http://new.local/actuator/health',                'Новое приложение')) AS s(name, url, descr)
   ON t.name = s.name
 WHEN MATCHED THEN UPDATE SET description = s.descr
 WHEN NOT MATCHED THEN INSERT (name, health_url, description) VALUES (s.name, s.url, s.descr);
SELECT name, description FROM apps ORDER BY id;
ROLLBACK;

\echo
\echo '=== 4.2 Транзакции: атомарность ==='
SELECT count(*) AS checks_before FROM health_checks;
BEGIN;
INSERT INTO health_checks (app_id, checked_at, status) SELECT id, now(), 'UP' FROM apps;
SELECT count(*) AS checks_inside_tx FROM health_checks;
ROLLBACK;
SELECT count(*) AS checks_after_rollback FROM health_checks;

\echo
\echo '=== 4.3 Оптимизация: EXPLAIN ANALYZE ==='
\echo '-- Запрос: число неуспешных проверок приложения shop-api за 7 суток'
\echo '-- Вариант 1: индекс idx_health_checks_app_time удалён (внутри транзакции с откатом)'
BEGIN;
DROP INDEX idx_health_checks_app_time;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT count(*) FILTER (WHERE status <> 'UP') FROM health_checks
 WHERE app_id = (SELECT id FROM apps WHERE name = 'shop-api') AND checked_at >= now() - interval '7 days';
ROLLBACK;
\echo '-- Вариант 2: составной индекс (app_id, checked_at) на месте'
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT count(*) FILTER (WHERE status <> 'UP') FROM health_checks
 WHERE app_id = (SELECT id FROM apps WHERE name = 'shop-api') AND checked_at >= now() - interval '7 days';

\echo
\echo '-- Запрос: последние 10 неуспешных проверок приложения'
\echo '-- Вариант 1: без частичного индекса'
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT id, checked_at, status, failure_reason FROM health_checks
 WHERE app_id = (SELECT id FROM apps WHERE name = 'shop-api') AND status <> 'UP'
 ORDER BY checked_at DESC LIMIT 10;
\echo '-- Вариант 2: частичный индекс по неуспешным проверкам (создан в транзакции, откатывается)'
BEGIN;
CREATE INDEX idx_hc_failures ON health_checks (app_id, checked_at DESC) WHERE status <> 'UP';
ANALYZE health_checks;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY ON)
SELECT id, checked_at, status, failure_reason FROM health_checks
 WHERE app_id = (SELECT id FROM apps WHERE name = 'shop-api') AND status <> 'UP'
 ORDER BY checked_at DESC LIMIT 10;
ROLLBACK;
