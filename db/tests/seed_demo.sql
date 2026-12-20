-- Демонстрационные данные для тестов: 3 приложения, 100 суток проверок раз в минуту (около 432 тысяч строк)
\set ON_ERROR_STOP on
BEGIN;
ALTER TABLE health_checks DISABLE TRIGGER USER;
ALTER TABLE apps DISABLE TRIGGER USER;

INSERT INTO apps (name, health_url, created_at, description) VALUES
 ('shop-api',    'http://shop.example.local:8080/actuator/health',    now() - interval '100 days', 'Интернет-магазин'),
 ('billing',     'http://billing.example.local:8080/actuator/health', now() - interval '100 days', 'Биллинг'),
 ('auth-service','http://auth.example.local:8080/actuator/health',    now() - interval '100 days', 'Сервис авторизации');

INSERT INTO users (username, password_hash, role) VALUES
 ('admin', crypt('admin123', gen_salt('bf', 10)), 'ADMIN'),
 ('user',  crypt('user123',  gen_salt('bf', 10)), 'USER');

-- 40 закрытых инцидентов на приложение
INSERT INTO downtime_periods (app_id, started_at, ended_at, reason)
SELECT a.id, s, s + make_interval(mins => 2 + (g * 7 % 25)),
       (ARRAY['SERVICE_DOWN', 'TIMEOUT', 'CONNECTION_ERROR', 'HTTP_5XX'])[1 + g % 4]
  FROM apps a
 CROSS JOIN generate_series(1, 40) g
 CROSS JOIN LATERAL (SELECT date_trunc('minute', now() - interval '100 days') + make_interval(hours => (g * 58 + a.id * 5)::int)) t(s);

-- проверки раз в минуту; во время инцидента статус отличается от UP
INSERT INTO health_checks (app_id, checked_at, status, http_code, response_time_ms, failure_reason)
SELECT a.id, ts,
       CASE WHEN d.id IS NULL THEN 'UP' WHEN d.reason = 'SERVICE_DOWN' THEN 'DOWN' ELSE 'UNREACHABLE' END,
       CASE WHEN d.id IS NULL THEN 200 WHEN d.reason = 'SERVICE_DOWN' THEN 503 WHEN d.reason = 'HTTP_5XX' THEN 500 END,
       CASE WHEN d.id IS NULL THEN 2 + (random() * 8)::int WHEN d.reason = 'TIMEOUT' THEN 5000 ELSE 3 END,
       d.reason
  FROM apps a
 CROSS JOIN generate_series(date_trunc('minute', now() - interval '100 days'),
                            date_trunc('minute', now()) - interval '1 minute', interval '1 minute') ts
  LEFT JOIN downtime_periods d ON d.app_id = a.id AND ts >= d.started_at AND ts < d.ended_at;

UPDATE apps a SET last_status = h.status, last_checked_at = h.checked_at
  FROM (SELECT DISTINCT ON (app_id) app_id, status, checked_at FROM health_checks ORDER BY app_id, checked_at DESC) h
 WHERE h.app_id = a.id;

ALTER TABLE health_checks ENABLE TRIGGER USER;
ALTER TABLE apps ENABLE TRIGGER USER;
COMMIT;
ANALYZE apps, health_checks, downtime_periods, users;
