-- V2: модификация существующих таблиц (ALTER TABLE)

-- apps: новые столбцы и ограничения
ALTER TABLE apps ADD COLUMN IF NOT EXISTS description            VARCHAR(255);
ALTER TABLE apps ADD COLUMN IF NOT EXISTS check_interval_seconds INTEGER NOT NULL DEFAULT 60;
ALTER TABLE apps ADD COLUMN IF NOT EXISTS last_status            VARCHAR(16);      -- денормализованное поле (поддерживается триггером)
ALTER TABLE apps ADD COLUMN IF NOT EXISTS last_checked_at        TIMESTAMPTZ;      -- денормализованное поле (поддерживается триггером)
ALTER TABLE apps ADD CONSTRAINT chk_apps_interval    CHECK (check_interval_seconds >= 10);
ALTER TABLE apps ADD CONSTRAINT chk_apps_url         CHECK (health_url ~ '^https?://');
ALTER TABLE apps ADD CONSTRAINT chk_apps_last_status CHECK (last_status IS NULL OR last_status IN ('UP', 'DOWN', 'UNREACHABLE'));

-- health_checks: ограничения на значения, расширение текста ошибки
ALTER TABLE health_checks ADD CONSTRAINT chk_hc_resp_time CHECK (response_time_ms IS NULL OR response_time_ms >= 0);
ALTER TABLE health_checks ADD CONSTRAINT chk_hc_reason    CHECK (failure_reason IS NULL OR failure_reason IN
    ('SERVICE_DOWN', 'TIMEOUT', 'CONNECTION_ERROR', 'HTTP_5XX', 'HTTP_4XX', 'INVALID_RESPONSE'));
ALTER TABLE health_checks ALTER COLUMN error_message TYPE VARCHAR(1000);

-- downtime_periods: корректность интервала и не более одного открытого периода на приложение
ALTER TABLE downtime_periods ADD CONSTRAINT chk_dp_order  CHECK (ended_at IS NULL OR ended_at >= started_at);
ALTER TABLE downtime_periods ADD CONSTRAINT chk_dp_reason CHECK (reason IN
    ('SERVICE_DOWN', 'TIMEOUT', 'CONNECTION_ERROR', 'HTTP_5XX', 'HTTP_4XX', 'INVALID_RESPONSE'));
CREATE UNIQUE INDEX IF NOT EXISTS uq_downtime_open ON downtime_periods (app_id) WHERE ended_at IS NULL;

-- users: признак активности и дата создания
ALTER TABLE users ADD COLUMN IF NOT EXISTS enabled    BOOLEAN     NOT NULL DEFAULT TRUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now();
