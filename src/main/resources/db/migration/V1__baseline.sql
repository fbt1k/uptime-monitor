-- Схема БД сервиса мониторинга (PostgreSQL)
-- Создание БД и пользователя (выполнить от суперпользователя):
--   CREATE USER monitor WITH PASSWORD 'monitor';
--   CREATE DATABASE monitor OWNER monitor;

CREATE TABLE IF NOT EXISTS users (
    id            BIGSERIAL PRIMARY KEY,
    username      VARCHAR(64)  NOT NULL UNIQUE,
    password_hash VARCHAR(100) NOT NULL,
    role          VARCHAR(16)  NOT NULL CHECK (role IN ('ADMIN', 'USER'))
);

CREATE TABLE IF NOT EXISTS apps (
    id         BIGSERIAL PRIMARY KEY,
    name       VARCHAR(100) NOT NULL UNIQUE,
    health_url VARCHAR(500) NOT NULL,
    enabled    BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS health_checks (
    id               BIGSERIAL PRIMARY KEY,
    app_id           BIGINT      NOT NULL REFERENCES apps (id) ON DELETE CASCADE,
    checked_at       TIMESTAMPTZ NOT NULL,
    status           VARCHAR(16) NOT NULL CHECK (status IN ('UP', 'DOWN', 'UNREACHABLE')),
    http_code        INTEGER,
    response_time_ms BIGINT,
    failure_reason   VARCHAR(32),
    error_message    VARCHAR(500)
);
CREATE INDEX IF NOT EXISTS idx_health_checks_app_time ON health_checks (app_id, checked_at);

CREATE TABLE IF NOT EXISTS downtime_periods (
    id         BIGSERIAL PRIMARY KEY,
    app_id     BIGINT      NOT NULL REFERENCES apps (id) ON DELETE CASCADE,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at   TIMESTAMPTZ,
    reason     VARCHAR(32) NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_downtime_app_start ON downtime_periods (app_id, started_at);
