-- V3: новые таблицы - справочник ролей, журнал аудита, журнал резервного копирования

CREATE TABLE IF NOT EXISTS app_roles (
    name        VARCHAR(16)  PRIMARY KEY,
    description VARCHAR(100) NOT NULL
);
INSERT INTO app_roles (name, description) VALUES
    ('ADMIN', 'Администратор: конфигурирование и статистика'),
    ('USER',  'Пользователь API: только статистика')
ON CONFLICT (name) DO NOTHING;

-- проверка CHECK заменяется внешним ключом на справочник ролей
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check;
ALTER TABLE users ADD CONSTRAINT fk_users_role FOREIGN KEY (role) REFERENCES app_roles (name)
    ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE TABLE IF NOT EXISTS audit_log (
    id         BIGSERIAL   PRIMARY KEY,
    table_name VARCHAR(64) NOT NULL,
    operation  VARCHAR(6)  NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE', 'PURGE')),
    row_id     BIGINT,
    old_data   JSONB,
    new_data   JSONB,
    changed_by VARCHAR(64) NOT NULL DEFAULT session_user,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_audit_table_time ON audit_log (table_name, changed_at);

CREATE TABLE IF NOT EXISTS backup_log (
    id               BIGSERIAL   PRIMARY KEY,
    started_at       TIMESTAMPTZ NOT NULL,
    finished_at      TIMESTAMPTZ,
    status           VARCHAR(10) NOT NULL CHECK (status IN ('RUNNING', 'OK', 'FAILED')),
    file_name        VARCHAR(255),
    size_bytes       BIGINT,
    duration_seconds INTEGER,
    message          VARCHAR(500)
);
