-- Учётная запись для LibreOffice Base (глава 1): только чтение через представления и функции.
-- Выполняется суперпользователем после 00_roles.sql. Пароль заменить на свой.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'base_user') THEN
    CREATE ROLE base_user LOGIN PASSWORD 'base_demo_change_me' IN ROLE monitor_reader;
  END IF;
END $$;
