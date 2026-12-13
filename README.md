# uptime-monitor

Сервис мониторинга доступности приложений. По cron опрашивает `/actuator/health` целевых приложений, сохраняет результаты и периоды недоступности в PostgreSQL, отдаёт статистику через JSON API.

Стек: Java 21, Spring Boot 3.3, Spring Data JPA, Spring Security (HTTP Basic, BCrypt), PostgreSQL, Maven.

## Структура репозитория

- `src/main/java` - код сервиса (`model`, `repo`, `service`, `web`, `security`)
- `src/main/resources` - `application.yml`, `schema.sql` (выполняется при старте)
- `src/test` - тесты опроса (UP, DOWN, таймаут, отказ соединения, 5xx, некорректный ответ)
- `sql` - `schema.sql` для ручного создания таблиц
- `target-app` - тестовая целевая система (порт 8081) с ручным переключением health
- `docs` - материалы для отчёта

## Запуск

1. Клонировать репозиторий.
2. Создать БД и пользователя (psql от суперпользователя):

```sql
CREATE USER monitor WITH PASSWORD 'monitor';
CREATE DATABASE monitor OWNER monitor;
```

3. Таблицы создаются автоматически из `src/main/resources/schema.sql`. Вручную: `psql -U monitor -d monitor -f sql/schema.sql`.
4. При необходимости задать переменные окружения: `DB_URL`, `DB_USER`, `DB_PASSWORD`, `MONITOR_ADMIN_PASSWORD`, `MONITOR_USER_PASSWORD`. Значения по умолчанию в `application.yml`.
5. Запустить сервис: `mvn spring-boot:run` (порт 8080).
6. Запустить тестовую целевую систему: `cd target-app && mvn spring-boot:run` (порт 8081).

При первом запуске создаются пользователи `admin` (роль ADMIN) и `user` (роль USER), в БД хранятся только BCrypt-хэши. Пароли по умолчанию: `admin123` и `user123`.

Периодичность опроса: `monitor.cron` в `application.yml` (по умолчанию каждую минуту), таймаут запроса: `monitor.http-timeout-seconds`.

Тесты: `mvn test`.

## API

Авторизация: HTTP Basic. `/api/admin/**` - только ADMIN, `/api/stats/**` - ADMIN и USER, `/actuator/health` - без авторизации.

Добавить приложение:

```bash
curl -u admin:admin123 -X POST http://localhost:8080/api/admin/apps \
  -H "Content-Type: application/json" \
  -d '{"name":"target-app","healthUrl":"http://localhost:8081/actuator/health"}'
```

Список и удаление:

```bash
curl -u admin:admin123 http://localhost:8080/api/admin/apps
curl -u admin:admin123 -X DELETE http://localhost:8080/api/admin/apps/1
```

Процент доступности (время в ISO-8601, UTC; `appId` необязателен):

```bash
curl -u user:user123 "http://localhost:8080/api/stats/uptime?from=2026-12-08T00:00:00Z&to=2026-12-14T00:00:00Z"
```

Пример ответа:

```json
[{"appId":1,"appName":"target-app","from":"2026-12-08T10:00:00Z","to":"2026-12-09T10:00:00Z","uptimePercent":99.861,"downtimeSeconds":120}]
```

Периоды недоступности:

```bash
curl -u user:user123 "http://localhost:8080/api/stats/downtimes?from=2026-12-08T00:00:00Z&to=2026-12-14T00:00:00Z"
```

```json
[{"appId":1,"appName":"target-app","downtimes":[{"from":"2026-12-08T10:05:00Z","to":"2026-12-08T10:07:00Z","reason":"SERVICE_DOWN","durationSeconds":120,"ongoing":false}]}]
```

Здоровье самого сервиса: `curl http://localhost:8080/actuator/health` возвращает `{"status":"UP"}`.

## Как система различает сбои

| Ситуация | Статус проверки | Причина (reason) |
|---|---|---|
| Ответ 2xx и `{"status":"UP"}` | UP | - |
| Ответ `{"status":"DOWN"}` (обычно HTTP 503) | DOWN | SERVICE_DOWN |
| Нет ответа за таймаут | UNREACHABLE | TIMEOUT |
| Отказ соединения, DNS | UNREACHABLE | CONNECTION_ERROR |
| 5xx без корректного тела | UNREACHABLE | HTTP_5XX |
| 4xx | UNREACHABLE | HTTP_4XX |
| Тело не соответствует формату health | UNREACHABLE | INVALID_RESPONSE |

Любой статус кроме UP открывает период недоступности в `downtime_periods`, первый UP его закрывает.
Процент доступности: `(общее время - время недоступности) / общее время * 100`. Если приложение добавлено позже начала интервала, считается с момента добавления.

## Проверка сценариев на target-app

```bash
curl -X POST http://localhost:8081/toggle/down     # SERVICE_DOWN
curl -X POST http://localhost:8081/toggle/up
curl -X POST http://localhost:8081/toggle/hang     # TIMEOUT
curl -X POST http://localhost:8081/toggle/unhang
# остановить процесс target-app                    # CONNECTION_ERROR
```
