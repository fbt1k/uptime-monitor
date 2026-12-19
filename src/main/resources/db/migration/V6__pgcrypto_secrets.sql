-- V6: шифрование чувствительных полей (pgcrypto)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- учётные данные доступа к целевому приложению хранятся зашифрованными
ALTER TABLE apps ADD COLUMN IF NOT EXISTS auth_secret_enc BYTEA;

-- ключ передаётся параметром сеанса monitor.secret_key и в БД не хранится
CREATE OR REPLACE FUNCTION set_app_secret(p_app_id BIGINT, p_secret TEXT) RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp AS $$
    UPDATE apps SET auth_secret_enc = pgp_sym_encrypt(p_secret, current_setting('monitor.secret_key'))
     WHERE id = p_app_id
$$;

CREATE OR REPLACE FUNCTION get_app_secret(p_app_id BIGINT) RETURNS TEXT
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
    SELECT pgp_sym_decrypt(auth_secret_enc, current_setting('monitor.secret_key')) FROM apps WHERE id = p_app_id
$$;

REVOKE ALL ON FUNCTION set_app_secret(BIGINT, TEXT), get_app_secret(BIGINT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION set_app_secret(BIGINT, TEXT), get_app_secret(BIGINT) TO monitor_app;
