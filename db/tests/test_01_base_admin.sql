\set VERBOSITY terse
\pset null '(null)'
\echo '=== Проверки ввода в форме администратора (подключение под base_admin) ==='
\echo '-- 1. корректное добавление приложения'
BEGIN;
INSERT INTO apps (name, health_url, description, check_interval_seconds) VALUES ('crm-web', 'https://crm.example.local/actuator/health', 'CRM', 60) RETURNING id, name, enabled, check_interval_seconds;
ROLLBACK;
\echo '-- 2. пустое имя (NOT NULL)'
BEGIN; INSERT INTO apps (name, health_url) VALUES (NULL, 'http://x.local/h'); ROLLBACK;
\echo '-- 3. адрес без http:// (CHECK chk_apps_url)'
BEGIN; INSERT INTO apps (name, health_url) VALUES ('bad-url', 'ftp://x.local/h'); ROLLBACK;
\echo '-- 4. интервал меньше 10 секунд (CHECK chk_apps_interval)'
BEGIN; INSERT INTO apps (name, health_url, check_interval_seconds) VALUES ('fast', 'http://x.local/h', 5); ROLLBACK;
\echo '-- 5. повторное имя (UNIQUE)'
BEGIN; INSERT INTO apps (name, health_url) VALUES ('shop-api', 'http://dup.local/h'); ROLLBACK;
\echo '-- 6. слишком длинное имя (VARCHAR(100))'
BEGIN; INSERT INTO apps (name, health_url) VALUES (repeat('x', 101), 'http://x.local/h'); ROLLBACK;
\echo '-- 7. редактирование и удаление (каскад) разрешены, аудит ведётся триггером'
BEGIN;
UPDATE apps SET description = 'изменено из Base' WHERE name = 'billing';
DELETE FROM apps WHERE name = 'auth-service';
SELECT name FROM apps ORDER BY id;
ROLLBACK;
\echo '-- 8. запись в таблицу проверок запрещена'
BEGIN; INSERT INTO health_checks (app_id, checked_at, status) SELECT id, now(), 'UP' FROM apps LIMIT 1; ROLLBACK;
