-- V5: права доступа, представления (роли создаёт admin/00_roles.sql)

-- закрыть доступ по умолчанию
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL PROCEDURES IN SCHEMA public FROM PUBLIC;

GRANT USAGE ON SCHEMA public TO monitor_admin, monitor_app, monitor_reader, monitor_backup;

-- представления для читателей: без внутренних адресов и секретов
CREATE OR REPLACE VIEW v_app_status AS
    SELECT a.id, a.name, a.enabled, a.last_status, a.last_checked_at,
           (SELECT count(*) FROM downtime_periods d WHERE d.app_id = a.id AND d.ended_at IS NULL) AS open_incidents
      FROM apps a;

CREATE OR REPLACE VIEW v_downtimes AS
    SELECT d.id, a.name AS app_name, d.started_at, d.ended_at, d.reason
      FROM downtime_periods d JOIN apps a ON a.id = d.app_id;

-- представление с правами вызывающего (security_invoker): читатель без доступа к таблице получит отказ
CREATE OR REPLACE VIEW v_checks_invoker WITH (security_invoker = true) AS
    SELECT id, app_id, checked_at, status, failure_reason FROM health_checks;

-- служебная учётная запись сервиса (роль monitor_app): рабочие таблицы
GRANT SELECT, INSERT, UPDATE, DELETE ON apps, downtime_periods TO monitor_app;
GRANT SELECT, INSERT, DELETE         ON health_checks          TO monitor_app;   -- UPDATE запрещён по замыслу
GRANT SELECT, INSERT, UPDATE         ON users                  TO monitor_app;
GRANT SELECT                         ON app_roles              TO monitor_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public          TO monitor_app;

-- читатель: только представления и функции расчёта
GRANT SELECT ON v_app_status, v_downtimes, v_checks_invoker TO monitor_reader;
GRANT EXECUTE ON FUNCTION uptime_percent(BIGINT, TIMESTAMPTZ, TIMESTAMPTZ)  TO monitor_reader, monitor_admin, monitor_app;
GRANT EXECUTE ON FUNCTION availability_report(TIMESTAMPTZ, TIMESTAMPTZ)     TO monitor_reader, monitor_admin, monitor_app;

-- администратор БД: чтение всего, управление конфигурацией, обслуживание
GRANT SELECT ON ALL TABLES IN SCHEMA public TO monitor_admin;
GRANT INSERT, UPDATE, DELETE ON apps TO monitor_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO monitor_admin;
GRANT EXECUTE ON PROCEDURE purge_old_checks(INTEGER, BIGINT) TO monitor_admin;

-- резервное копирование: журнал резервных копий
GRANT SELECT, INSERT, UPDATE ON backup_log TO monitor_backup;
GRANT USAGE, SELECT ON SEQUENCE backup_log_id_seq TO monitor_backup;
