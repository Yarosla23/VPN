# AndVPN implementation roadmap

Каждый этап должен оставлять проект в состоянии, где `docker compose up --build` поднимает web, worker, PostgreSQL и Redis.

## Этап 1. Bootstrap Rails

- Rails app с PostgreSQL, Hotwire, Tailwind, Sidekiq и Redis.
- Dockerfile и `docker-compose.yml`.
- Devise/Pundit/Rack::Attack подключены как базовая инфраструктура.
- Стартовая страница и health endpoint `/up`.

## Этап 2. Auth и RBAC

- `User` через Devise.
- Роли `admin`, `operator`, `viewer`.
- Seed первого admin.
- Базовые Pundit policies и layout для `/admin`.

## Этап 3. Базовая доменная схема

- Модели и миграции: `VpnServer`, `VpnConfig`, `ServerMetric`, `ServiceState`, `AuditLog`, `TelegramAccount`, `BotCommand`.
- Enum, индексы, связи и валидации.
- Минимальные model tests.

## Этап 4. Admin UI MVP

- Dashboard `/admin`.
- CRUD для VPN configs.
- Read/manage экран VPN servers.
- Audit logs page.
- Компоненты статусов и метрик на Tailwind.

## Этап 5. Безопасный SSH layer

- `Ssh::CommandRegistry` с allowlist.
- `Ssh::Client` через `net-ssh`.
- `Ssh::CommandResult`.
- Timeout, обработка ошибок, тесты запрета unknown commands.

## Этап 6. AmneziaWG config lifecycle

- Создание, активация, деактивация, отзыв и перевыпуск peer/config.
- Renderer `.conf`.
- QR generation через `rqrcode`.
- Audit log для каждого действия.

## Этап 7. Monitoring dashboard

- `Server::MetricsCollector`.
- `CollectServerMetricsJob`.
- Последние CPU/RAM/disk/network метрики.
- Статусы SSH, AmneziaWG, BBR, Xray/X3ray.

## Этап 8. Telegram MVP

- Webhook endpoint с secret path/token.
- Авторизация Telegram ID через `telegram_accounts`.
- Команды `/status`, `/load`, `/configs`, `/config`, `/config_qr`.
- Логирование `bot_commands` и `audit_logs`.

## Этап 9. Whitelist и сервисные операции

- `WhitelistRule`.
- Apply job с rollback-подходом.
- BBR checker.
- Xray/X3ray status checker.
- Безопасные операции только через SSH allowlist.

## Этап 10. Production hardening

- Rack::Attack rules.
- Structured logs и фильтрация секретов.
- Healthcheck `/admin/health`.
- Backup/restore-test план.
- Staging config, secrets review, deployment checklist.
