-- Роли кластера PostgreSQL. Выполняется один раз суперпользователем (postgres):
--   sudo -u postgres psql -d monitor -f db/admin/00_roles.sql
-- Роли без LOGIN - групповые; реальные учётные записи создаются отдельно и получают членство в группах.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'monitor_admin')  THEN CREATE ROLE monitor_admin  NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'monitor_app')    THEN CREATE ROLE monitor_app    NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'monitor_reader') THEN CREATE ROLE monitor_reader NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'monitor_backup') THEN CREATE ROLE monitor_backup NOLOGIN; END IF;
END $$;
-- администратор БД включает права читателя; роль резервного копирования читает все данные (PostgreSQL 14+)
GRANT monitor_reader TO monitor_admin;
GRANT pg_read_all_data TO monitor_backup;
