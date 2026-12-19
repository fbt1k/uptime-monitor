-- V4: хранимые функции, процедура и триггеры

-- Процент доступности (аналог StatsService.uptime на уровне СУБД)
CREATE OR REPLACE FUNCTION uptime_percent(p_app_id BIGINT, p_from TIMESTAMPTZ, p_to TIMESTAMPTZ)
RETURNS NUMERIC
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
    v_created TIMESTAMPTZ;
    v_start   TIMESTAMPTZ;
    v_end     TIMESTAMPTZ;
    v_total   NUMERIC;
    v_down    NUMERIC;
BEGIN
    IF p_from >= p_to THEN
        RAISE EXCEPTION 'from must be earlier than to' USING ERRCODE = '22023';
    END IF;
    SELECT created_at INTO v_created FROM apps WHERE id = p_app_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'app % not found', p_app_id USING ERRCODE = 'P0002';
    END IF;
    v_end   := LEAST(p_to, now());
    v_start := GREATEST(p_from, v_created);
    IF v_start >= v_end THEN
        RETURN NULL;
    END IF;
    v_total := floor(extract(epoch FROM (v_end - v_start)));
    SELECT COALESCE(SUM(floor(extract(epoch FROM
               (LEAST(COALESCE(ended_at, v_end), v_end) - GREATEST(started_at, v_start))))), 0)
      INTO v_down
      FROM downtime_periods
     WHERE app_id = p_app_id AND started_at < v_end AND (ended_at IS NULL OR ended_at > v_start);
    IF v_total = 0 THEN
        RETURN 100;
    END IF;
    RETURN round((v_total - v_down) / v_total * 100, 3);
END $$;

-- Сводный отчёт по всем приложениям
CREATE OR REPLACE FUNCTION availability_report(p_from TIMESTAMPTZ, p_to TIMESTAMPTZ)
RETURNS TABLE (app_id BIGINT, app_name VARCHAR, uptime_percent NUMERIC, incidents BIGINT)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
    SELECT a.id, a.name, uptime_percent(a.id, p_from, p_to),
           (SELECT count(*) FROM downtime_periods d
             WHERE d.app_id = a.id AND d.started_at < p_to AND (d.ended_at IS NULL OR d.ended_at > p_from))
      FROM apps a
     ORDER BY a.id
$$;

-- Процедура очистки устаревших проверок с записью в журнал аудита
CREATE OR REPLACE PROCEDURE purge_old_checks(p_retention_days INTEGER, INOUT p_deleted BIGINT DEFAULT 0)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF p_retention_days IS NULL OR p_retention_days < 1 THEN
        RAISE EXCEPTION 'retention_days must be >= 1' USING ERRCODE = '22023';
    END IF;
    DELETE FROM health_checks WHERE checked_at < now() - make_interval(days => p_retention_days);
    GET DIAGNOSTICS p_deleted = ROW_COUNT;
    INSERT INTO audit_log (table_name, operation, row_id, new_data)
    VALUES ('health_checks', 'PURGE', NULL, jsonb_build_object('retention_days', p_retention_days, 'deleted', p_deleted));
EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'purge_old_checks failed: %', SQLERRM;
    RAISE;
END $$;

-- Триггер 1: аудит изменений таблицы apps (секретное поле в журнал не попадает)
CREATE OR REPLACE FUNCTION trg_audit_apps() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_log (table_name, operation, row_id, new_data)
        VALUES (TG_TABLE_NAME, 'INSERT', NEW.id, to_jsonb(NEW) - 'auth_secret_enc');
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO audit_log (table_name, operation, row_id, old_data, new_data)
        VALUES (TG_TABLE_NAME, 'UPDATE', NEW.id, to_jsonb(OLD) - 'auth_secret_enc', to_jsonb(NEW) - 'auth_secret_enc');
        RETURN NEW;
    ELSE
        INSERT INTO audit_log (table_name, operation, row_id, old_data)
        VALUES (TG_TABLE_NAME, 'DELETE', OLD.id, to_jsonb(OLD) - 'auth_secret_enc');
        RETURN OLD;
    END IF;
END $$;

CREATE TRIGGER trg_apps_audit_ins AFTER INSERT ON apps
    FOR EACH ROW EXECUTE FUNCTION trg_audit_apps();
-- UPDATE журналируется только при изменении бизнес-полей (денормализованные поля last_* не засоряют журнал)
CREATE TRIGGER trg_apps_audit_upd AFTER UPDATE ON apps
    FOR EACH ROW WHEN (OLD.name IS DISTINCT FROM NEW.name OR OLD.health_url IS DISTINCT FROM NEW.health_url
                    OR OLD.enabled IS DISTINCT FROM NEW.enabled OR OLD.description IS DISTINCT FROM NEW.description
                    OR OLD.check_interval_seconds IS DISTINCT FROM NEW.check_interval_seconds)
    EXECUTE FUNCTION trg_audit_apps();
CREATE TRIGGER trg_apps_audit_del AFTER DELETE ON apps
    FOR EACH ROW EXECUTE FUNCTION trg_audit_apps();

-- Триггер 2: поддержание денормализованных полей apps.last_status / last_checked_at
CREATE OR REPLACE FUNCTION trg_health_checks_last() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
    UPDATE apps
       SET last_status = NEW.status, last_checked_at = NEW.checked_at
     WHERE id = NEW.app_id AND (last_checked_at IS NULL OR last_checked_at <= NEW.checked_at);
    RETURN NULL;
END $$;

CREATE TRIGGER trg_hc_after_insert AFTER INSERT ON health_checks
    FOR EACH ROW EXECUTE FUNCTION trg_health_checks_last();

-- Триггер 3: история проверок неизменяема (запрет UPDATE)
CREATE OR REPLACE FUNCTION trg_health_checks_append_only() RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'health_checks is append-only: UPDATE is forbidden' USING ERRCODE = 'integrity_constraint_violation';
END $$;

CREATE TRIGGER trg_hc_no_update BEFORE UPDATE ON health_checks
    FOR EACH ROW EXECUTE FUNCTION trg_health_checks_append_only();
