# AndVPN: Rails-монолит для администрирования VPN-сервера

## 1. Краткое описание проекта

AndVPN - монолитное Ruby on Rails приложение для администрирования собственного VPN-сервера на AmneziaWG.

Цель проекта:

- управлять VPN-конфигами и пользователями;
- безопасно выполнять административные операции на VPN-сервере по SSH;
- выдавать конфиги через веб-интерфейс и Telegram-бота;
- мониторить состояние сервера, AmneziaWG и дополнительных сетевых сервисов;
- вести audit log всех важных действий;
- сохранить архитектуру простой, расширяемой и production-ready.

Технический стек:

- Backend: Ruby on Rails.
- Frontend: Tailwind CSS, Hotwire, Turbo, Stimulus.
- Background jobs: Sidekiq.
- Scheduler: sidekiq-cron или whenever.
- Cache/queue: Redis.
- Database: PostgreSQL.
- VPN: AmneziaWG на сервере `194.5.65.238`.
- Server access: SSH, отдельный системный пользователь с минимальными правами.
- Telegram: webhook или long polling для development, webhook для production.

Главный принцип безопасности: Rails-приложение не должно напрямую собирать shell-команды из пользовательского ввода. Все серверные операции выполняются через ограниченный SSH layer, allowlist действий и валидацию параметров.

## 2. Архитектурная схема текстом

```text
Admin Browser
  |
  | HTTPS
  v
Rails Monolith
  |
  |-- Admin UI: Tailwind + Turbo + Stimulus
  |-- Auth/RBAC: users, roles, policies
  |-- VPN domain: vpn_configs, vpn_servers
  |-- Monitoring domain: server_metrics, service_states
  |-- Telegram domain: telegram_accounts, bot_commands
  |-- Audit domain: audit_logs
  |
  | Background jobs
  |-- collect server metrics
  |-- sync AmneziaWG state
  |-- generate QR/config files
  |-- process Telegram commands
  |
  | SSH through safe service layer
  v
VPN Server 194.5.65.238
  |
  |-- AmneziaWG
  |-- optional Xray/X3ray
  |-- firewall/whitelist rules
  |-- BBR status
  |-- system metrics
```

Слои приложения:

- Controllers принимают HTTP-запросы, проверяют авторизацию и вызывают use-case сервисы.
- Policies описывают, кто может выполнять действие.
- Services содержат бизнес-логику и интеграцию с SSH, Telegram, мониторингом.
- Jobs выполняют долгие операции и регулярный сбор данных.
- Models хранят состояние, связи и базовые валидации.
- Views/components отображают dashboard, списки, формы и логи.

## 3. Основные сущности и связи

### User

Администратор или оператор панели.

Роли:

- `admin` - полный доступ, управление пользователями, серверами, настройками.
- `operator` - управление VPN-конфигами, просмотр dashboard, ограниченный доступ к серверным настройкам.
- `viewer` - только просмотр dashboard, конфигов и логов без опасных действий.

Связи:

- `has_many :vpn_configs`
- `has_many :audit_logs`
- `has_one :telegram_account`

### VpnServer

Описание управляемого VPN-сервера.

Минимально нужен один сервер:

- host: `194.5.65.238`
- protocol: `ssh`
- vpn_type: `amneziawg`
- state: active/degraded/unreachable

Связи:

- `has_many :vpn_configs`
- `has_many :server_metrics`
- `has_many :service_states`
- `has_many :whitelist_rules`

### VpnConfig

VPN-конфиг, который можно выдать пользователю.

Состояния:

- `draft`
- `active`
- `disabled`
- `revoked`
- `rotating`
- `failed`

Связи:

- `belongs_to :vpn_server`
- `belongs_to :user, optional: true`
- `has_many :audit_logs`

### TelegramAccount

Связка Rails-пользователя с Telegram ID.

Используется для проверки, кто может выполнять команды через бота.

### ServerMetric

Снимок состояния сервера:

- CPU;
- RAM;
- disk;
- network RX/TX;
- load average;
- collected_at.

### ServiceState

Текущее состояние сервисов:

- `amneziawg`;
- `ssh`;
- `xray`;
- `x3ray`;
- `firewall`;
- `bbr`.

### WhitelistRule

Правило доступа или firewall whitelist.

Важно: whitelist должен быть описан декларативно в базе, а применение на сервере должно идти через безопасный apply-сервис с rollback.

### AuditLog

Неизменяемая запись о важном действии:

- кто выполнил действие;
- над какой сущностью;
- какой был результат;
- с какого IP;
- через какой канал: web, telegram, job;
- безопасный payload без секретов.

## 4. Схема базы данных

### users

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| email | string | Уникальный email |
| encrypted_password | string | Пароль Devise |
| role | integer | admin/operator/viewer |
| name | string | Отображаемое имя |
| active | boolean | Активен ли пользователь |
| last_sign_in_at | datetime | Последний вход |
| created_at / updated_at | datetime | Timestamps |

Индексы:

- unique index on `email`
- index on `role`

### vpn_servers

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| name | string | Название сервера |
| host | inet/string | IP или hostname |
| ssh_port | integer | Обычно 22 |
| ssh_user | string | Системный пользователь |
| vpn_type | string | `amneziawg` |
| status | integer | active/degraded/unreachable/disabled |
| metadata | jsonb | Без секретов |
| last_seen_at | datetime | Последний успешный SSH/healthcheck |
| created_at / updated_at | datetime | Timestamps |

Секреты не хранятся в этой таблице. Пароль SSH берется только из ENV.

### vpn_configs

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| uuid | uuid | Внешний безопасный идентификатор |
| vpn_server_id | bigint | FK |
| user_id | bigint/null | Владелец или получатель |
| name | string | Название конфига |
| status | integer | draft/active/disabled/revoked/rotating/failed |
| public_key | string | Public key |
| encrypted_private_key | text/null | Если нужно хранить private key, только шифрованно |
| assigned_to_label | string/null | Метка клиента |
| allowed_ips | string | Например `10.8.0.12/32` |
| endpoint | string | Endpoint сервера |
| last_used_at | datetime/null | Если метрика доступна |
| activated_at | datetime/null | Дата активации |
| disabled_at | datetime/null | Дата деактивации |
| revoked_at | datetime/null | Дата отзыва |
| metadata | jsonb | Лимиты и не секретные параметры |
| created_at / updated_at | datetime | Timestamps |

Индексы:

- unique index on `uuid`
- index on `vpn_server_id`
- index on `user_id`
- index on `status`

### server_metrics

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| vpn_server_id | bigint | FK |
| cpu_usage | decimal | CPU percent |
| ram_used_mb | integer | RAM used |
| ram_total_mb | integer | RAM total |
| disk_used_mb | integer | Disk used |
| disk_total_mb | integer | Disk total |
| network_rx_bytes | bigint | RX |
| network_tx_bytes | bigint | TX |
| load_average | decimal | Load average |
| raw | jsonb | Сырые безопасные данные |
| collected_at | datetime | Когда собрано |
| created_at / updated_at | datetime | Timestamps |

Индексы:

- index on `vpn_server_id, collected_at`

### whitelist_rules

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| vpn_server_id | bigint | FK |
| name | string | Название |
| cidr | string | IP/CIDR |
| port | integer/null | Порт, если нужен |
| protocol | string | tcp/udp/any |
| status | integer | pending/applied/disabled/failed |
| applied_at | datetime/null | Когда применено |
| metadata | jsonb | Комментарии, source |
| created_at / updated_at | datetime | Timestamps |

Валидации:

- CIDR должен парситься через `IPAddr`.
- protocol только из allowlist.
- port 1..65535.

### service_states

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| vpn_server_id | bigint | FK |
| service_name | string | amneziawg/ssh/xray/x3ray/firewall/bbr |
| status | integer | ok/warning/error/unknown |
| version | string/null | Версия |
| details | jsonb | Без секретов |
| checked_at | datetime | Когда проверено |
| created_at / updated_at | datetime | Timestamps |

Индексы:

- unique index on `vpn_server_id, service_name`

### audit_logs

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| user_id | bigint/null | Кто выполнил |
| auditable_type | string/null | Тип сущности |
| auditable_id | bigint/null | ID сущности |
| action | string | Действие |
| channel | string | web/telegram/job/system |
| ip_address | inet/string/null | IP администратора |
| status | string | success/failure |
| metadata | jsonb | Без секретов |
| created_at | datetime | Когда |

Audit log лучше не редактировать и не удалять из UI.

### telegram_accounts

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| user_id | bigint | FK |
| telegram_id | bigint | Telegram user ID |
| username | string/null | Username |
| active | boolean | Доступ разрешен |
| last_seen_at | datetime/null | Последняя команда |
| created_at / updated_at | datetime | Timestamps |

Индексы:

- unique index on `telegram_id`
- unique index on `user_id`

### bot_commands

| Поле | Тип | Назначение |
| --- | --- | --- |
| id | bigint | Primary key |
| telegram_account_id | bigint/null | Кто вызвал |
| command | string | Команда |
| payload | jsonb | Без секретов |
| status | string | received/processed/failed/denied |
| response_summary | text/null | Краткий результат |
| created_at / updated_at | datetime | Timestamps |

## 5. Структура Rails-проекта

```text
app/
  controllers/
    admin/
      dashboard_controller.rb
      vpn_configs_controller.rb
      vpn_servers_controller.rb
      whitelist_rules_controller.rb
      service_states_controller.rb
      audit_logs_controller.rb
      telegram_settings_controller.rb
    telegram/
      webhooks_controller.rb

  models/
    user.rb
    vpn_server.rb
    vpn_config.rb
    server_metric.rb
    whitelist_rule.rb
    service_state.rb
    audit_log.rb
    telegram_account.rb
    bot_command.rb

  policies/
    application_policy.rb
    vpn_config_policy.rb
    vpn_server_policy.rb
    whitelist_rule_policy.rb
    audit_log_policy.rb

  services/
    audit/
      recorder.rb
    ssh/
      client.rb
      command_result.rb
      command_registry.rb
    vpn/
      config_creator.rb
      config_activator.rb
      config_deactivator.rb
      config_revoker.rb
      config_rotator.rb
      config_renderer.rb
      qr_code_generator.rb
    server/
      metrics_collector.rb
      health_checker.rb
      service_state_checker.rb
      whitelist_applier.rb
      bbr_checker.rb
      xray_manager.rb
    telegram/
      update_router.rb
      command_handler.rb
      admin_authorizer.rb
      response_builder.rb

  jobs/
    collect_server_metrics_job.rb
    sync_vpn_state_job.rb
    apply_whitelist_rule_job.rb
    process_telegram_update_job.rb

  views/
    admin/
      dashboard/
      vpn_configs/
      vpn_servers/
      whitelist_rules/
      audit_logs/
      telegram_settings/

  components/
    metric_card_component.rb
    status_badge_component.rb
    audit_log_row_component.rb

  javascript/
    controllers/
      dashboard_controller.js
      clipboard_controller.js
      confirm_controller.js
```

Гемы:

```ruby
gem "devise"
gem "pundit"
gem "sidekiq"
gem "sidekiq-cron"
gem "net-ssh"
gem "rqrcode"
gem "rotp"
gem "rack-attack"
gem "dotenv-rails", groups: [:development, :test]
```

Опционально:

```ruby
gem "view_component"
gem "pagy"
gem "discard"
```

## 6. Основные сервисные объекты

### SSH layer

Отвечает только за безопасное подключение и выполнение заранее разрешенных команд.

Правила:

- host, user и port берутся из `vpn_servers`;
- пароль или ключ SSH берется только из ENV;
- команды выбираются из allowlist;
- пользовательский ввод валидируется до передачи в SSH layer;
- результат команды возвращается структурированным объектом;
- все ошибки логируются без секретов;
- есть timeout;
- есть ограниченные retries для idempotent-команд;
- Rails не должен выполнять произвольный shell.

Рекомендуемый подход на сервере:

- создать пользователя `andvpn`;
- запретить ему shell-доступ к лишним операциям;
- разрешить через sudo только один wrapper: `/usr/local/sbin/andvpn-admin`;
- wrapper сам валидирует action и аргументы;
- sudoers правило ограничивает конкретную команду.

Пример sudoers:

```text
andvpn ALL=(root) NOPASSWD: /usr/local/sbin/andvpn-admin
```

### VPN services

- `Vpn::ConfigCreator` - создает запись в БД и вызывает серверную операцию создания peer.
- `Vpn::ConfigActivator` - активирует peer на сервере и обновляет статус.
- `Vpn::ConfigDeactivator` - отключает peer без удаления истории.
- `Vpn::ConfigRevoker` - отзывает конфиг и исключает повторное использование.
- `Vpn::ConfigRotator` - перевыпускает ключи и сохраняет историю операции.
- `Vpn::ConfigRenderer` - формирует текстовый конфиг без утечки лишних данных.
- `Vpn::QrCodeGenerator` - генерирует QR-код из готового конфига.

### Server services

- `Server::MetricsCollector` - собирает CPU/RAM/disk/network.
- `Server::HealthChecker` - проверяет SSH и базовую доступность.
- `Server::ServiceStateChecker` - проверяет AmneziaWG, Xray/X3ray, firewall, BBR.
- `Server::WhitelistApplier` - применяет whitelist правила с rollback.
- `Server::BbrChecker` - проверяет и, если разрешено, включает BBR.
- `Server::XrayManager` - проверяет и управляет дополнительными сервисами, если они установлены.

### Audit service

`Audit::Recorder` должен вызываться для:

- создания, активации, деактивации, отзыва и перевыпуска VPN-конфига;
- изменения whitelist;
- изменения server settings;
- Telegram-команд;
- неуспешных попыток доступа;
- ошибок SSH-команд.

## 7. Telegram bot architecture

Production-вариант: Telegram webhook.

Flow:

```text
Telegram
  |
  | POST /telegram/webhook/:secret
  v
Telegram::WebhooksController
  |
  | verify secret token
  v
ProcessTelegramUpdateJob
  |
  v
Telegram::UpdateRouter
  |
  |-- Telegram::AdminAuthorizer
  |-- Telegram::CommandHandler
  |-- Telegram::ResponseBuilder
```

Команды:

- `/start` - проверка доступа и краткий статус.
- `/status` - статус сервера и AmneziaWG.
- `/load` - CPU/RAM/disk/network.
- `/configs` - список доступных конфигов.
- `/new_config <label>` - создать конфиг.
- `/config <uuid>` - получить конфиг текстом.
- `/config_file <uuid>` - получить `.conf` файлом.
- `/config_qr <uuid>` - получить QR-код.
- `/disable <uuid>` - деактивировать конфиг.
- `/activate <uuid>` - активировать конфиг.
- `/reissue <uuid>` - перевыпустить конфиг.

Защита:

- Telegram ID должен существовать в `telegram_accounts` и быть активным.
- Команды проверяются через тот же RBAC, что и web UI.
- Webhook URL содержит секрет из ENV.
- Дополнительно проверяется `X-Telegram-Bot-Api-Secret-Token`, если используется.
- Все команды пишутся в `bot_commands` и `audit_logs`.
- Неавторизованным пользователям бот не раскрывает детали.

## 8. Dashboard и мониторинг

Dashboard показывает:

- CPU usage;
- RAM usage;
- disk usage;
- network RX/TX;
- active VPN configs;
- disabled/revoked configs;
- AmneziaWG status;
- SSH status;
- BBR status;
- Xray/X3ray status, если установлены;
- последние SSH ошибки;
- последние audit log события;
- время последнего успешного сбора метрик.

Обновление:

- `CollectServerMetricsJob` запускается раз в 30-60 секунд.
- После сохранения метрик можно broadcast через Turbo Streams.
- UI использует metric cards и status badges.
- Исторические графики можно добавить после MVP.

Минимальная структура dashboard:

```text
/admin
  top metrics row:
    CPU | RAM | Disk | Network
  services row:
    SSH | AmneziaWG | BBR | Xray/X3ray
  configs summary:
    active | disabled | revoked | failed
  activity:
    last audit logs | last errors
```

## 9. Безопасность

Обязательные правила:

- SSH-пароль хранится только в ENV: `VPN_SERVER_SSH_PASSWORD`.
- Telegram bot token хранится только в ENV: `TELEGRAM_BOT_TOKEN`.
- Rails credentials или ENV используются для секретов, но не обычные таблицы БД.
- Private keys, если хранятся, шифруются через Active Record Encryption.
- В логах не должно быть токенов, паролей, private keys, полных конфигов.
- Все опасные действия требуют авторизации через Pundit.
- Все важные действия пишутся в audit log.
- Web UI защищен CSRF.
- Telegram webhook защищен secret path и secret token.
- Включить rate limiting через Rack::Attack.
- Серверный пользователь SSH должен иметь минимальные права.
- `sudo` разрешает только конкретный wrapper.
- Все входные параметры валидируются.
- CIDR валидируется через `IPAddr`.
- UUID валидируется через Rails формат/тип UUID.
- Shell-команды не собираются из raw user input.
- Для операций изменения состояния нужен rollback-подход.

Что нельзя делать:

- хранить SSH пароль в коде;
- хранить Telegram token в git;
- писать `ssh.exec!("wg set #{params[:name]} ...")`;
- принимать имя интерфейса, путь файла или shell-фрагмент от пользователя без allowlist;
- отдавать конфиги неавторизованным Telegram ID;
- логировать полный VPN-конфиг.

## 10. DevOps-план

### Создание проекта

```bash
rails new andvpn -d postgresql -j esbuild -c tailwind
cd andvpn
bundle add devise pundit sidekiq sidekiq-cron net-ssh rqrcode rack-attack
bin/rails db:create
```

### `.env.example`

```dotenv
RAILS_ENV=development
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/andvpn_development
REDIS_URL=redis://localhost:6379/0

VPN_SERVER_HOST=194.5.65.238
VPN_SERVER_SSH_PORT=22
VPN_SERVER_SSH_USER=andvpn
VPN_SERVER_SSH_PASSWORD=change-me
VPN_SERVER_COMMAND_WRAPPER=/usr/local/sbin/andvpn-admin

TELEGRAM_BOT_TOKEN=change-me
TELEGRAM_WEBHOOK_SECRET=change-me
TELEGRAM_WEBHOOK_SECRET_TOKEN=change-me

APP_HOST=https://vpn-admin.example.com
RAILS_MASTER_KEY=change-me
```

### Production deployment

Вариант 1: systemd + PostgreSQL + Redis на отдельном сервере.

Процессы:

- Rails web: Puma.
- Sidekiq worker.
- PostgreSQL.
- Redis.
- Nginx reverse proxy.

Вариант 2: Docker Compose.

Сервисы:

- `web`;
- `worker`;
- `postgres`;
- `redis`;
- `nginx` или внешний reverse proxy.

### systemd пример для web

```ini
[Unit]
Description=AndVPN Rails Web
After=network.target

[Service]
Type=simple
WorkingDirectory=/var/www/andvpn/current
EnvironmentFile=/etc/andvpn/env
ExecStart=/usr/bin/bundle exec puma -C config/puma.rb
Restart=always
RestartSec=5
User=deploy

[Install]
WantedBy=multi-user.target
```

### systemd пример для Sidekiq

```ini
[Unit]
Description=AndVPN Sidekiq
After=network.target

[Service]
Type=simple
WorkingDirectory=/var/www/andvpn/current
EnvironmentFile=/etc/andvpn/env
ExecStart=/usr/bin/bundle exec sidekiq
Restart=always
RestartSec=5
User=deploy

[Install]
WantedBy=multi-user.target
```

### Scheduler

Пример `config/sidekiq_cron.yml`:

```yaml
collect_server_metrics:
  cron: "*/1 * * * *"
  class: "CollectServerMetricsJob"

sync_vpn_state:
  cron: "*/5 * * * *"
  class: "SyncVpnStateJob"
```

### Backup

- PostgreSQL dump каждый день.
- Хранение backup вне основного сервера.
- Retention: 7 daily, 4 weekly, 6 monthly.
- Регулярный restore-test на staging.

### Healthcheck

Endpoints:

- `/up` - Rails app alive.
- `/admin/health` - доступно только admin/operator, показывает БД, Redis, SSH, AmneziaWG.

## 11. Пошаговый roadmap разработки MVP

### Этап 1. Bootstrap Rails

- Создать Rails-проект.
- Подключить PostgreSQL.
- Подключить Tailwind.
- Настроить Devise.
- Создать роли пользователей.
- Настроить Pundit.
- Создать первого admin через seed.

### Этап 2. Базовые модели и миграции

- `users`
- `vpn_servers`
- `vpn_configs`
- `server_metrics`
- `service_states`
- `audit_logs`
- `telegram_accounts`

После миграций добавить model specs на валидации и enum.

### Этап 3. Admin UI

- Layout для `/admin`.
- Dashboard.
- CRUD для VPN configs.
- CRUD/read-only для VPN servers.
- Audit logs page.
- Basic Tailwind components.

### Этап 4. SSH layer

- Реализовать `Ssh::Client`.
- Реализовать `Ssh::CommandRegistry`.
- Добавить timeout и нормальные ошибки.
- Добавить тесты на запрет неизвестных команд.
- Подготовить server-side wrapper `/usr/local/sbin/andvpn-admin`.

### Этап 5. AmneziaWG MVP

- Создание peer/config.
- Активация.
- Деактивация.
- Отзыв.
- Рендер `.conf`.
- QR-code generation.
- Audit log для всех операций.

### Этап 6. Dashboard metrics

- `Server::MetricsCollector`.
- `CollectServerMetricsJob`.
- Отображение последних метрик.
- Turbo refresh cards.
- Статусы SSH и AmneziaWG.

### Этап 7. Telegram MVP

- Webhook controller.
- Telegram account authorization.
- `/status`, `/load`, `/configs`.
- Выдача конфига текстом/файлом/QR.
- Audit log команд.

### Этап 8. Whitelist и сервисные настройки

- `whitelist_rules`.
- Apply через job.
- Проверка текущей конфигурации.
- Rollback при ошибке.
- BBR checker.
- Xray/X3ray status checker.

### Этап 9. Production hardening

- Rack::Attack.
- Error tracking.
- Backup.
- Healthcheck.
- Structured logs.
- Secrets review.
- Staging окружение.
- Restore-test backup.

## 12. Что делать после MVP

- История трафика по конфигам, если AmneziaWG позволяет получить надежные данные.
- Лимиты по времени, трафику или количеству устройств.
- Expiring configs.
- Billing/subscription layer, если проект станет коммерческим.
- Multi-server support.
- Server provisioning automation.
- Более подробные графики метрик.
- WebAuthn/2FA для администраторов.
- Импорт существующих peer configs.
- Экспорт audit logs.
- Notifications в Telegram при ошибках сервера.

## 13. Примеры кода для ключевых частей

### SSH service object

```ruby
# app/services/ssh/command_result.rb
module Ssh
  CommandResult = Data.define(:success?, :stdout, :stderr, :exit_code)
end
```

```ruby
# app/services/ssh/command_registry.rb
module Ssh
  class CommandRegistry
    UUID_FORMAT = /\A[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i
    SAFE_LABEL_FORMAT = /\A[a-zA-Z0-9._-]{1,64}\z/

    COMMANDS = {
      health: [],
      metrics: [],
      awg_status: [],
      create_peer: [:uuid, :label],
      activate_peer: [:uuid],
      disable_peer: [:uuid],
      revoke_peer: [:uuid],
      render_config: [:uuid],
      bbr_status: [],
      xray_status: []
    }.freeze

    def self.build!(name, args = {})
      command_name = name.to_sym
      expected_args = COMMANDS.fetch(command_name) do
        raise ArgumentError, "Unknown SSH command: #{command_name}"
      end

      argv = [wrapper_path, command_name.to_s]

      expected_args.each do |arg_name|
        value = args.fetch(arg_name)
        argv << validate_arg!(arg_name, value)
      end

      argv
    end

    def self.wrapper_path
      ENV.fetch("VPN_SERVER_COMMAND_WRAPPER", "/usr/local/sbin/andvpn-admin")
    end

    def self.validate_arg!(name, value)
      string = value.to_s

      case name
      when :uuid
        raise ArgumentError, "Invalid uuid" unless string.match?(UUID_FORMAT)
      when :label
        raise ArgumentError, "Invalid label" unless string.match?(SAFE_LABEL_FORMAT)
      else
        raise ArgumentError, "Unsupported argument: #{name}"
      end

      string
    end
  end
end
```

```ruby
# app/services/ssh/client.rb
require "net/ssh"
require "shellwords"
require "timeout"

module Ssh
  class Client
    DEFAULT_TIMEOUT = 10

    def initialize(vpn_server:, timeout: DEFAULT_TIMEOUT)
      @vpn_server = vpn_server
      @timeout = timeout
    end

    def execute(command_name, args = {})
      argv = CommandRegistry.build!(command_name, args)
      command = Shellwords.join(argv)

      Timeout.timeout(@timeout) do
        stdout = +""
        stderr = +""
        exit_code = nil

        Net::SSH.start(
          @vpn_server.host,
          @vpn_server.ssh_user,
          port: @vpn_server.ssh_port,
          password: ENV.fetch("VPN_SERVER_SSH_PASSWORD"),
          non_interactive: true,
          verify_host_key: :always
        ) do |ssh|
          ssh.open_channel do |channel|
            channel.exec(command) do |_ch, success|
              raise "SSH command execution failed" unless success

              channel.on_data { |_ch, data| stdout << data }
              channel.on_extended_data { |_ch, _type, data| stderr << data }
              channel.on_request("exit-status") { |_ch, data| exit_code = data.read_long }
            end
          end

          ssh.loop
        end

        CommandResult.new(
          success?: exit_code == 0,
          stdout: stdout,
          stderr: stderr,
          exit_code: exit_code
        )
      end
    rescue Timeout::Error => e
      CommandResult.new(success?: false, stdout: "", stderr: "timeout: #{e.class}", exit_code: nil)
    rescue Net::SSH::Exception, KeyError, ArgumentError => e
      CommandResult.new(success?: false, stdout: "", stderr: e.class.name, exit_code: nil)
    end
  end
end
```

### VpnConfig model

```ruby
# app/models/vpn_config.rb
class VpnConfig < ApplicationRecord
  belongs_to :vpn_server
  belongs_to :user, optional: true

  enum :status, {
    draft: 0,
    active: 1,
    disabled: 2,
    revoked: 3,
    rotating: 4,
    failed: 5
  }

  encrypts :private_key, deterministic: false, ignore_case: false

  validates :uuid, presence: true, uniqueness: true
  validates :name, presence: true, length: { maximum: 80 }
  validates :allowed_ips, presence: true
  validates :public_key, length: { maximum: 200 }, allow_blank: true

  before_validation :ensure_uuid

  scope :recent, -> { order(created_at: :desc) }

  def can_be_issued?
    active? && user.present?
  end

  private

  def ensure_uuid
    self.uuid ||= SecureRandom.uuid
  end
end
```

### Admin controller

```ruby
# app/controllers/admin/vpn_configs_controller.rb
module Admin
  class VpnConfigsController < Admin::BaseController
    before_action :set_vpn_config, only: %i[show edit update destroy activate disable revoke reissue]

    def index
      authorize VpnConfig
      @vpn_configs = policy_scope(VpnConfig).includes(:user, :vpn_server).recent
    end

    def show
      authorize @vpn_config
    end

    def new
      @vpn_config = VpnConfig.new
      authorize @vpn_config
    end

    def create
      authorize VpnConfig

      result = Vpn::ConfigCreator.call(
        actor: current_user,
        params: vpn_config_params
      )

      if result.success?
        redirect_to admin_vpn_config_path(result.vpn_config), notice: "VPN config created"
      else
        @vpn_config = result.vpn_config || VpnConfig.new(vpn_config_params)
        flash.now[:alert] = result.error
        render :new, status: :unprocessable_entity
      end
    end

    def activate
      authorize @vpn_config
      Vpn::ConfigActivator.call(actor: current_user, vpn_config: @vpn_config)
      redirect_to admin_vpn_config_path(@vpn_config), notice: "VPN config activated"
    end

    def disable
      authorize @vpn_config
      Vpn::ConfigDeactivator.call(actor: current_user, vpn_config: @vpn_config)
      redirect_to admin_vpn_config_path(@vpn_config), notice: "VPN config disabled"
    end

    def revoke
      authorize @vpn_config
      Vpn::ConfigRevoker.call(actor: current_user, vpn_config: @vpn_config)
      redirect_to admin_vpn_config_path(@vpn_config), notice: "VPN config revoked"
    end

    def reissue
      authorize @vpn_config
      Vpn::ConfigRotator.call(actor: current_user, vpn_config: @vpn_config)
      redirect_to admin_vpn_config_path(@vpn_config), notice: "VPN config reissued"
    end

    private

    def set_vpn_config
      @vpn_config = VpnConfig.find_by!(uuid: params[:id])
    end

    def vpn_config_params
      params.require(:vpn_config).permit(:vpn_server_id, :user_id, :name, :assigned_to_label, :allowed_ips)
    end
  end
end
```

### Telegram command handler

```ruby
# app/services/telegram/command_handler.rb
module Telegram
  class CommandHandler
    def initialize(account:, message:)
      @account = account
      @message = message
      @user = account.user
    end

    def call
      command, *args = @message.text.to_s.split(/\s+/)

      case command
      when "/status"
        status
      when "/load"
        load
      when "/config"
        config(args.first)
      when "/disable"
        disable(args.first)
      else
        ResponseBuilder.text("Unknown command")
      end
    end

    private

    def status
      server = VpnServer.active.first
      states = server.service_states.order(:service_name)

      ResponseBuilder.text(
        states.map { |state| "#{state.service_name}: #{state.status}" }.join("\n")
      )
    end

    def load
      server = VpnServer.active.first
      metric = server.server_metrics.order(collected_at: :desc).first

      return ResponseBuilder.text("No metrics yet") unless metric

      ResponseBuilder.text(
        "CPU: #{metric.cpu_usage}%\nRAM: #{metric.ram_used_mb}/#{metric.ram_total_mb} MB\nDisk: #{metric.disk_used_mb}/#{metric.disk_total_mb} MB"
      )
    end

    def config(uuid)
      vpn_config = VpnConfig.find_by!(uuid: uuid)
      raise Pundit::NotAuthorizedError unless VpnConfigPolicy.new(@user, vpn_config).show?

      rendered = Vpn::ConfigRenderer.call(vpn_config:)
      ResponseBuilder.document(filename: "#{vpn_config.name}.conf", body: rendered.body)
    end

    def disable(uuid)
      vpn_config = VpnConfig.find_by!(uuid: uuid)
      raise Pundit::NotAuthorizedError unless VpnConfigPolicy.new(@user, vpn_config).disable?

      Vpn::ConfigDeactivator.call(actor: @user, vpn_config:, channel: "telegram")
      ResponseBuilder.text("Config disabled")
    end
  end
end
```

### Server metrics collector

```ruby
# app/services/server/metrics_collector.rb
module Server
  class MetricsCollector
    def self.call(vpn_server:)
      new(vpn_server:).call
    end

    def initialize(vpn_server:)
      @vpn_server = vpn_server
      @ssh = Ssh::Client.new(vpn_server:)
    end

    def call
      result = @ssh.execute(:metrics)

      unless result.success?
        ServiceState.upsert(
          {
            vpn_server_id: @vpn_server.id,
            service_name: "ssh",
            status: :error,
            details: { error: result.stderr },
            checked_at: Time.current
          },
          unique_by: %i[vpn_server_id service_name]
        )
        return
      end

      payload = JSON.parse(result.stdout)

      ServerMetric.create!(
        vpn_server: @vpn_server,
        cpu_usage: payload.fetch("cpu_usage"),
        ram_used_mb: payload.fetch("ram_used_mb"),
        ram_total_mb: payload.fetch("ram_total_mb"),
        disk_used_mb: payload.fetch("disk_used_mb"),
        disk_total_mb: payload.fetch("disk_total_mb"),
        network_rx_bytes: payload.fetch("network_rx_bytes"),
        network_tx_bytes: payload.fetch("network_tx_bytes"),
        load_average: payload.fetch("load_average"),
        raw: payload,
        collected_at: Time.current
      )
    rescue JSON::ParserError, KeyError => e
      Audit::Recorder.call(
        actor: nil,
        action: "server.metrics.parse_failed",
        channel: "job",
        status: "failure",
        metadata: { vpn_server_id: @vpn_server.id, error: e.class.name }
      )
    end
  end
end
```

### `.env.example`

```dotenv
# Rails
RAILS_ENV=development
APP_HOST=http://localhost:3000
RAILS_MASTER_KEY=replace-with-real-master-key

# Database
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/andvpn_development

# Redis / Sidekiq
REDIS_URL=redis://localhost:6379/0

# VPN server
VPN_SERVER_HOST=194.5.65.238
VPN_SERVER_SSH_PORT=22
VPN_SERVER_SSH_USER=andvpn
VPN_SERVER_SSH_PASSWORD=replace-with-real-password
VPN_SERVER_COMMAND_WRAPPER=/usr/local/sbin/andvpn-admin

# Telegram
TELEGRAM_BOT_TOKEN=replace-with-real-token
TELEGRAM_WEBHOOK_SECRET=replace-with-random-secret-path
TELEGRAM_WEBHOOK_SECRET_TOKEN=replace-with-telegram-secret-token

# Security
RACK_ATTACK_ENABLED=true
```

## 14. Server-side wrapper contract

Rails вызывает только wrapper:

```text
/usr/local/sbin/andvpn-admin <action> [args...]
```

Минимальные actions:

- `health`
- `metrics`
- `awg_status`
- `create_peer <uuid> <label>`
- `activate_peer <uuid>`
- `disable_peer <uuid>`
- `revoke_peer <uuid>`
- `render_config <uuid>`
- `bbr_status`
- `xray_status`

Wrapper должен:

- валидировать action через case/allowlist;
- валидировать UUID и label;
- возвращать JSON для machine-readable команд;
- возвращать exit code `0` при успехе;
- возвращать non-zero exit code при ошибке;
- не печатать секреты в stderr/stdout;
- делать backup конфигурации перед изменением;
- применять rollback, если reload AmneziaWG/firewall не прошел.

Rails не должен знать внутренние shell-команды AmneziaWG. Это граница ответственности DevOps-слоя.

## 15. Критерии готовности MVP

MVP можно считать готовым, если:

- admin может войти в web UI;
- есть RBAC admin/operator/viewer;
- можно создать, активировать, деактивировать, отозвать и перевыпустить VPN config;
- конфиг можно скачать как `.conf`;
- можно получить QR-код;
- Telegram bot выдает конфиг только авторизованному Telegram ID;
- dashboard показывает последние метрики сервера;
- SSH ошибки отображаются и пишутся в audit log;
- секреты отсутствуют в git и логах;
- есть `.env.example`;
- есть backup plan;
- есть healthcheck;
- есть базовые model/service specs.

