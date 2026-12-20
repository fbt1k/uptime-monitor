# Словарь данных (Приложение Б)

Сформирован из системного каталога PostgreSQL (information_schema) для миграций V1-V6. Описания полей добавлены вручную.


## Таблица `app_roles`: Справочник ролей

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `name` | VARCHAR(16) | нет |  | Название роли (первичный ключ) |
| `description` | VARCHAR(100) | нет |  | Описание роли |

## Таблица `apps`: Наблюдаемые приложения (конфигурация)

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор приложения (суррогатный ключ) |
| `name` | VARCHAR(100) | нет |  | Уникальное имя наблюдаемого приложения |
| `health_url` | VARCHAR(500) | нет |  | Адрес /actuator/health, должен начинаться с http:// или https:// |
| `enabled` | BOOLEAN | нет | `true` | Признак: опрашивать ли приложение |
| `created_at` | TIMESTAMPTZ | нет | `now()` | Момент добавления в систему |
| `description` | VARCHAR(255) | да |  | Произвольное описание |
| `check_interval_seconds` | INTEGER | нет | `60` | Желаемый интервал проверки, не менее 10 секунд |
| `last_status` | VARCHAR(16) | да |  | Статус последней проверки (денормализация, обновляется триггером) |
| `last_checked_at` | TIMESTAMPTZ | да |  | Время последней проверки (денормализация, обновляется триггером) |
| `auth_secret_enc` | BYTEA | да |  | Зашифрованные (pgcrypto) учётные данные доступа к приложению |

## Таблица `audit_log`: Журнал аудита

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор записи журнала |
| `table_name` | VARCHAR(64) | нет |  | Имя изменённой таблицы |
| `operation` | VARCHAR(6) | нет |  | INSERT, UPDATE, DELETE или PURGE |
| `row_id` | BIGINT | да |  | Идентификатор изменённой строки |
| `old_data` | JSONB | да |  | Состояние строки до изменения (JSON) |
| `new_data` | JSONB | да |  | Состояние строки после изменения (JSON, без секретных полей) |
| `changed_by` | VARCHAR(64) | нет | `SESSION_USER` | Пользователь сеанса (session_user) |
| `changed_at` | TIMESTAMPTZ | нет | `now()` | Момент изменения |

## Таблица `backup_log`: Журнал резервного копирования

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор записи |
| `started_at` | TIMESTAMPTZ | нет |  | Начало резервного копирования |
| `finished_at` | TIMESTAMPTZ | да |  | Окончание |
| `status` | VARCHAR(10) | нет |  | RUNNING, OK или FAILED |
| `file_name` | VARCHAR(255) | да |  | Имя файла копии |
| `size_bytes` | BIGINT | да |  | Размер файла, байт |
| `duration_seconds` | INTEGER | да |  | Длительность, секунд |
| `message` | VARCHAR(500) | да |  | Текст ошибки при сбое |

## Таблица `downtime_periods`: Периоды недоступности

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор периода |
| `app_id` | BIGINT | нет |  | Внешний ключ на apps, каскадное удаление |
| `started_at` | TIMESTAMPTZ | нет |  | Начало недоступности |
| `ended_at` | TIMESTAMPTZ | да |  | Окончание; пусто, пока период не завершён (не более одного открытого на приложение) |
| `reason` | VARCHAR(32) | нет |  | Причина первого сбоя периода |

## Таблица `health_checks`: История всех проверок

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор проверки |
| `app_id` | BIGINT | нет |  | Внешний ключ на apps, каскадное удаление |
| `checked_at` | TIMESTAMPTZ | нет |  | Момент проверки |
| `status` | VARCHAR(16) | нет |  | Результат: UP, DOWN или UNREACHABLE |
| `http_code` | INTEGER | да |  | Код ответа HTTP, если ответ получен |
| `response_time_ms` | BIGINT | да |  | Время ответа в миллисекундах, не отрицательное |
| `failure_reason` | VARCHAR(32) | да |  | Причина сбоя: SERVICE_DOWN, TIMEOUT, CONNECTION_ERROR, HTTP_5XX, HTTP_4XX, INVALID_RESPONSE |
| `error_message` | VARCHAR(1000) | да |  | Текст ошибки |

## Таблица `users`: Учётные записи клиентов API

| Поле | Тип | NULL | По умолчанию | Описание |
|---|---|---|---|---|
| `id` | BIGSERIAL | нет | `sequence` | Идентификатор пользователя |
| `username` | VARCHAR(64) | нет |  | Уникальный логин |
| `password_hash` | VARCHAR(100) | нет |  | Хэш пароля BCrypt |
| `role` | VARCHAR(16) | нет |  | Внешний ключ на app_roles (ADMIN или USER) |
| `enabled` | BOOLEAN | нет | `true` | Признак активности учётной записи |
| `created_at` | TIMESTAMPTZ | нет | `now()` | Дата создания учётной записи |
