-- Учётная запись администратора для LibreOffice Base (глава 1): ввод и редактирование списка приложений.
-- Роль входит в monitor_admin (INSERT/UPDATE/DELETE на apps, чтение остальных таблиц). Пароль заменить на свой.
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'base_admin') THEN
    CREATE ROLE base_admin LOGIN PASSWORD 'base_admin_change_me' IN ROLE monitor_admin;
  END IF;
END $$;
