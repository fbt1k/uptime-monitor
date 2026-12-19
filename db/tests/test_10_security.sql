\set VERBOSITY terse
\pset null '(null)'
\echo '=== 10.1 Хэширование паролей (bcrypt) ==='
SELECT username, left(password_hash, 7) AS bcrypt_prefix, length(password_hash) AS hash_length FROM users ORDER BY username;
SELECT username,
       (password_hash = crypt('admin123', password_hash)) AS correct_password,
       (password_hash = crypt('wrong',    password_hash)) AS wrong_password
  FROM users WHERE username = 'admin';

\echo
\echo '=== 10.1 Шифрование чувствительного поля (pgcrypto) ==='
BEGIN;
SET LOCAL monitor.secret_key = 'demo-key-not-for-production';
SET LOCAL ROLE monitor_app;
SELECT set_app_secret(id, 'Bearer abc123-secret-token') FROM apps WHERE name = 'shop-api';
RESET ROLE;
\echo '-- как значение хранится в таблице (шифртекст)'
SELECT name, left(encode(auth_secret_enc, 'hex'), 40) || '...' AS stored_value, length(auth_secret_enc) AS bytes FROM apps WHERE name = 'shop-api';
\echo '-- расшифровка функцией с ключом сеанса'
SET LOCAL ROLE monitor_app;
SELECT get_app_secret(id) AS decrypted FROM apps WHERE name = 'shop-api';
RESET ROLE;
\echo '-- неверный ключ (ожидается ошибка)'
SET LOCAL monitor.secret_key = 'wrong-key';
SET LOCAL ROLE monitor_app;
SELECT get_app_secret(id) FROM apps WHERE name = 'shop-api';
ROLLBACK;
\echo '-- секрет не попадает в журнал аудита (INSERT нового приложения)'
BEGIN;
INSERT INTO apps (name, health_url) VALUES ('crypto-demo', 'http://c.local/h');
SELECT (new_data ? 'auth_secret_enc') AS secret_in_audit, jsonb_object_keys(new_data) FROM audit_log WHERE row_id = (SELECT id FROM apps WHERE name='crypto-demo') AND operation='INSERT' ORDER BY 2 LIMIT 3;
ROLLBACK;

\echo
\echo '=== 10.2 SQL-инъекции: уязвимая и защищённая функции ==='
CREATE SCHEMA IF NOT EXISTS sqli_demo;
CREATE OR REPLACE FUNCTION sqli_demo.find_app_unsafe(p_name TEXT) RETURNS TABLE (id BIGINT, name VARCHAR) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY EXECUTE 'SELECT id, name FROM apps WHERE name = ''' || p_name || '''';   -- конкатенация: уязвимо
END $$;
CREATE OR REPLACE FUNCTION sqli_demo.find_app_safe(p_name TEXT) RETURNS TABLE (id BIGINT, name VARCHAR) LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY EXECUTE 'SELECT id, name FROM apps WHERE name = $1' USING p_name;        -- параметр: безопасно
END $$;
\echo '-- обычный ввод'
SELECT * FROM sqli_demo.find_app_unsafe('shop-api');
\echo '-- вредоносный ввод: '' OR ''1''=''1  (небезопасная функция возвращает все приложения)'
SELECT * FROM sqli_demo.find_app_unsafe('x'' OR ''1''=''1');
\echo '-- тот же ввод в защищённую функцию (приложений не найдено)'
SELECT * FROM sqli_demo.find_app_safe('x'' OR ''1''=''1');
DROP SCHEMA sqli_demo CASCADE;
