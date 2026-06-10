# AndVPN architecture notes

Дата анализа: 2026-06-08.

Этот документ описывает текущее состояние Rails-приложения по коду в репозитории. Его цель - дать опорную карту перед дальнейшим рефакторингом и упрощением, а не заменить продуктовый blueprint или roadmap.

## 1. Назначение системы

AndVPN - server-rendered Rails-монолит для администрирования VPN-инфраструктуры через веб-панель. Основная задача приложения - хранить состояние VPN-серверов и клиентских конфигов, безопасно выполнять ограниченный набор SSH-операций на удаленном сервере, показывать мониторинг и вести аудит административных действий.

Текущие основные возможности:

- вход через Devise;
- единая админ-панель без ролевой модели;
- admin-панель `/admin`;
- CRUD VPN-серверов;
- создание, просмотр, скачивание и удаление VPN-конфигов;
- синхронизация конфигов с удаленного сервера;
- мониторинг SSH, AmneziaWG, BBR, Xray;
- управление bypass rules для прямого трафика;
- audit log;
- базовые Sidekiq jobs для мониторинга и синхронизации;
- deployment helper для remote wrapper script.

Telegram-модели уже есть (`TelegramAccount`, `BotCommand`), но HTTP endpoints и обработчик команд в текущем коде не реализованы.

## 2. Технический стек

- Ruby 3.4.2.
- Rails 7.2.x.
- PostgreSQL.
- Redis + Sidekiq.
- Devise для аутентификации.
- Rack::Attack подключен, но правила throttling пока не настроены.
- Hotwire/Turbo/Stimulus.
- Tailwind CSS.
- `net-ssh` для SSH.
- `rqrcode` для QR-кодов.
- Minitest под `test/`.

## 3. Высокоуровневые слои

```text
Browser
  |
  v
Rails controllers
  |
  |-- Devise authentication
  |-- strong params
  |
  v
Models / Services
  |
  |-- Active Record state
  |-- VPN use cases
  |-- Server observability
  |-- SSH command layer
  |-- Audit recorder
  |
  v
PostgreSQL + Redis + Sidekiq
  |
  v
Remote VPN server over SSH
  |
  v
/usr/local/sbin/andvpn-admin wrapper
```

```mermaid
flowchart TD
  browser["Admin browser"] --> rails["Rails monolith"]
  rails --> auth["Devise authentication"]
  rails --> admin_ui["Admin UI: ERB + Hotwire + Tailwind"]
  rails --> ar["Active Record models"]
  rails --> services["Service objects"]
  rails --> jobs["Active Job / Sidekiq jobs"]

  ar --> postgres[("PostgreSQL")]
  jobs --> redis[("Redis")]
  services --> ssh_layer["Ssh::Client + CommandRegistry"]
  ssh_layer --> wrapper["Remote andvpn-admin wrapper"]
  wrapper --> awg["AmneziaWG container"]
  wrapper --> xray["Xray service"]
  wrapper --> os["Linux metrics / systemctl / sysctl"]

  services --> audit["Audit::Recorder"]
  audit --> postgres
```

Главный runtime boundary - SSH wrapper на VPN-сервере. Rails не должен собирать произвольные shell-команды из пользовательского ввода. В текущем коде это в основном соблюдается через `Ssh::CommandRegistry`, но есть отдельный `Server::ScriptDeployer`, который напрямую выполняет remote shell-команды для загрузки wrapper script.

## 4. HTTP и UI

### Public area

- `HomeController#index` - публичная стартовая страница.
- Devise routes - вход/восстановление пароля.
- Rails health endpoint `/up`.
- PWA endpoints созданы Rails template-ом.

### Admin area

Все admin controllers наследуются от `Admin::BaseController`.

`Admin::BaseController`:

- использует layout `admin`;
- требует `authenticate_user!`.

Admin routes:

- `GET /admin` -> `Admin::DashboardController#show`;
- `resources :vpn_configs`;
- `resources :vpn_servers`, кроме `destroy`;
- member actions для серверов: `sync_configs`, `refresh_monitoring`, `deploy_script`, `ping`, `status`;
- `resources :vpn_bypass_rules`, кроме `show`;
- `resources :audit_logs`, только `index`.

### Controllers

`Admin::DashboardController`

- собирает сводные данные через `DashboardData`;
- рендерит view через local `dashboard`;
- отображает сервера, статусы конфигов, последние конфиги и audit events.

`Admin::VpnServersController`

- CRUD без destroy;
- `sync_configs` вызывает `Vpn::ConfigSyncer`;
- `refresh_monitoring` вызывает `Server::ObservabilityRefresher`;
- `deploy_script` вызывает `Server::ScriptDeployer`;
- `ping` ставит `PingServerJob`;
- `status` отдает Turbo Stream fragment с текущим статусом.

`Admin::VpnConfigsController`

- index/show/new/create/edit/update/destroy;
- `create` вызывает `Vpn::ConfigCreator`;
- `download_config` берет содержимое из `VpnConfig#config_file_content`;
- `qr_code` берет SVG из `VpnConfig#qr_svg`.

`Admin::VpnBypassRulesController`

- CRUD для bypass rules;
- управляет доменами, CIDR и привязкой правил к VPN-серверам.

`Admin::AuditLogsController`

- показывает audit log с `includes(:user, :auditable)`.

## 5. Доменная модель

```mermaid
erDiagram
  USER ||--o{ VPN_CONFIG : owns
  USER ||--o{ AUDIT_LOG : performs
  USER ||--o{ BOT_COMMAND : sends
  USER ||--o| TELEGRAM_ACCOUNT : links

  VPN_SERVER ||--o{ VPN_CONFIG : hosts
  VPN_SERVER ||--o{ SERVER_METRIC : records
  VPN_SERVER ||--o{ SERVICE_STATE : tracks
  VPN_SERVER ||--o{ AUDIT_LOG : audited_as_target
  VPN_SERVER ||--o{ VPN_BYPASS_RULE_ASSIGNMENT : has

  VPN_BYPASS_RULE ||--o{ VPN_BYPASS_RULE_ASSIGNMENT : assigned_by
  VPN_BYPASS_RULE_ASSIGNMENT }o--|| VPN_SERVER : server
  VPN_BYPASS_RULE_ASSIGNMENT }o--|| VPN_BYPASS_RULE : rule

  VPN_CONFIG ||--o{ AUDIT_LOG : audited_as_target
  TELEGRAM_ACCOUNT ||--o{ BOT_COMMAND : receives

  USER {
    bigint id
    string email
    string name
    boolean active
    datetime last_sign_in_at
  }

  VPN_SERVER {
    bigint id
    string name
    string host
    integer ssh_port
    string ssh_user
    string vpn_type
    string status
    jsonb metadata
    datetime last_seen_at
  }

  VPN_CONFIG {
    bigint id
    uuid uuid
    bigint vpn_server_id
    bigint user_id
    string name
    string vpn_type
    string status
    string allowed_ips
    string endpoint
    jsonb metadata
  }

  VPN_BYPASS_RULE {
    bigint id
    string name
    jsonb domains
    jsonb cidrs
    boolean enabled
    integer position
  }

  SERVER_METRIC {
    bigint id
    bigint vpn_server_id
    decimal cpu_usage
    integer ram_used_mb
    integer disk_used_mb
    datetime collected_at
  }

  SERVICE_STATE {
    bigint id
    bigint vpn_server_id
    string service_name
    string status
    jsonb details
    datetime checked_at
  }

  AUDIT_LOG {
    bigint id
    bigint user_id
    string auditable_type
    bigint auditable_id
    string action
    string result
    string channel
    datetime occurred_at
  }
```

### User

Назначение: пользователь admin-панели.

Поля:

- Devise поля email/password/reset/remember;
- `name`;
- `active`;
- `last_sign_in_at`.

Связи:

- `has_many :vpn_configs`;
- `has_many :audit_logs`;
- `has_many :bot_commands`;
- `has_one :telegram_account`.

Важное поведение:

- неактивные пользователи не проходят Devise authentication;
- любой активный пользователь с доступом к приложению считается администратором.

### VpnServer

Назначение: управляемый remote VPN-сервер.

Поля:

- `name`, `host`, `ssh_port`, `ssh_user`;
- `vpn_type`: `amneziawg` или `xray`;
- `status`: `active`, `degraded`, `unreachable`, `disabled`;
- `metadata`;
- `last_seen_at`;
- SSH credentials: `ssh_password`, `ssh_private_key`;
- `ssh_verify_host_key`;
- `command_wrapper`.

Связи:

- `has_many :vpn_configs`;
- `has_many :server_metrics`;
- `has_many :service_states`;
- `has_many :audit_logs`, polymorphic;
- `has_many :vpn_bypass_rule_assignments`;
- `has_many :vpn_bypass_rules`.

Важное поведение:

- `latest_metric` делает запрос к `server_metrics.recent_first.first`;
- `ssh_auth_method` выбирает key/password;
- `vpn_bypass_cidrs` и `vpn_bypass_domains` собирают enabled правила.

Точка внимания: SSH-секреты хранятся прямо в таблице `vpn_servers` как text. Для production это стоит заменить на Rails encrypted attributes, credentials-backed storage или другой secrets boundary.

### VpnConfig

Назначение: клиентский VPN-конфиг.

Поля:

- `uuid`;
- `vpn_server_id`;
- optional `user_id`;
- `name`;
- `status`: `draft`, `active`, `disabled`, `revoked`, `rotating`, `failed`;
- `vpn_type`: `amneziawg` или `xray`;
- `public_key`;
- `encrypted_private_key`;
- `assigned_to_label`;
- `allowed_ips`;
- `endpoint`;
- lifecycle timestamps;
- `metadata`.

Связи:

- `belongs_to :vpn_server`;
- optional `belongs_to :user`;
- `has_many :audit_logs`, polymorphic.

Важное поведение:

- генерирует UUID перед validation;
- позволяет draft без `allowed_ips` и `endpoint`, если ожидается remote provisioning;
- строит AmneziaWG config inline в модели;
- строит Xray config через `Vpn::XrayClientConfigBuilder`;
- генерирует QR SVG;
- считает `AllowedIPs` через server bypass rules.

Точка внимания: модель сейчас совмещает persistence, доменные инварианты, форматирование `.conf`, JSON config generation и QR generation.

### VpnBypassRule

Назначение: декларативные bypass rules для прямого трафика.

Поля:

- `name`;
- `description`;
- `domains` JSONB array;
- `cidrs` JSONB array;
- `enabled`;
- `position`.

Связи:

- `has_many :vpn_bypass_rule_assignments`;
- `has_many :vpn_servers`.

Важное поведение:

- нормализует domains/CIDRs из textarea-style inputs;
- валидирует domains regex-ом;
- валидирует CIDR через `IPAddr`;
- содержит `DEFAULT_RULES` и `seed_defaults!`;
- предоставляет `domains_text`/`cidrs_text` для форм.

### VpnBypassRuleAssignment

Join model между `VpnServer` и `VpnBypassRule`.

### ServerMetric

Назначение: исторический снимок метрик сервера.

Поля:

- CPU;
- RAM;
- disk;
- network RX/TX;
- load average;
- raw JSON;
- `collected_at`.

Связи:

- `belongs_to :vpn_server`.

### ServiceState

Назначение: текущее состояние сервисов на сервере.

Service names:

- `amneziawg`;
- `ssh`;
- `xray`;
- `x3ray`;
- `firewall`;
- `bbr`.

Statuses:

- `healthy`;
- `degraded`;
- `down`;
- `unknown`.

Важное поведение:

- уникальность по `vpn_server_id, service_name`;
- `record!` делает upsert-style `find_or_initialize_by` + `update!`.

### AuditLog

Назначение: журнал важных действий.

Поля:

- optional `user_id`;
- optional polymorphic `auditable`;
- `action`;
- `result`: `success`, `failure`, `denied`;
- `channel`: `web`, `telegram`, `job`;
- `ip_address`;
- `metadata`;
- `occurred_at`.

Точка внимания: audit log не защищен на уровне модели от изменения/удаления. UI сейчас только index, но модель допускает обычные updates/destroys через код.

### TelegramAccount

Назначение: связь Rails-пользователя с Telegram identity.

Пока используется только в модели/fixtures/tests.

### BotCommand

Назначение: запись команды Telegram bot.

Command names:

- `status`;
- `load`;
- `configs`;
- `config`;
- `config_qr`.

Statuses:

- `received`;
- `processed`;
- `failed`;
- `rejected`.

Пока нет контроллеров/jobs для обработки команд.

## 6. Сервисный слой

```mermaid
flowchart LR
  subgraph Controllers
    dashboard["Admin::DashboardController"]
    servers["Admin::VpnServersController"]
    configs["Admin::VpnConfigsController"]
    bypass["Admin::VpnBypassRulesController"]
    audit_controller["Admin::AuditLogsController"]
  end

  subgraph VPN
    creator["Vpn::ConfigCreator"]
    syncer["Vpn::ConfigSyncer"]
    payload["Vpn::RemoteConfigPayload"]
    ips["Vpn::AllowedIpsBuilder"]
    xray_builder["Vpn::XrayClientConfigBuilder"]
  end

  subgraph Server
    health["Server::HealthChecker"]
    metrics["Server::MetricsCollector"]
    states["Server::ServiceStateChecker"]
    refresh["Server::ObservabilityRefresher"]
    deploy["Server::ScriptDeployer"]
  end

  subgraph SSH
    client["Ssh::Client"]
    registry["Ssh::CommandRegistry"]
    result["Ssh::CommandResult"]
  end

  subgraph Persistence
    models["Active Record models"]
    audit["Audit::Recorder"]
  end

  configs --> creator
  configs --> xray_builder
  servers --> syncer
  servers --> refresh
  servers --> deploy
  servers --> models
  dashboard --> models
  bypass --> models
  audit_controller --> models

  creator --> client
  creator --> payload
  syncer --> client
  syncer --> payload
  refresh --> health
  refresh --> metrics
  refresh --> states
  health --> client
  metrics --> client
  states --> client
  client --> registry
  client --> result

  creator --> audit
  syncer --> audit
  refresh --> audit
  audit --> models
  payload --> models
  ips --> models
  xray_builder --> ips
```

### Audit

`Audit::Recorder`

- единая точка создания `AuditLog`;
- принимает actor/action/auditable/channel/result/metadata/ip;
- deep-stringify metadata;
- rescue all `StandardError`, логирует ошибку и возвращает `nil`.

Плюс: audit failures не ломают основной use case.

Минус: silently degraded audit может скрыть проблему с логированием важных действий. Для security-sensitive действий можно рассмотреть fail-closed или отдельный monitoring сигнал.

### SSH

`Ssh::CommandRegistry`

- allowlist remote actions;
- строит argv: `[wrapper_path, command_name, validated_args...]`;
- валидирует UUID и label;
- берет wrapper path из `vpn_server.command_wrapper` или default.

Allowed commands в Rails:

- `health`;
- `metrics`;
- `awg_status`;
- `list_peers`;
- `list_xray_clients`;
- `create_peer`;
- `create_xray_client`;
- `install_xray`;
- `xray_diagnostics`;
- `xray_self_test`;
- `activate_peer`;
- `disable_peer`;
- `revoke_peer`;
- `render_config`;
- `bbr_status`;
- `xray_status`.

`Ssh::Client`

- подключается через `Net::SSH.start`;
- выбирает password/key auth из `VpnServer`;
- делает `Shellwords.join(argv)`;
- исполняет command через SSH channel;
- возвращает `Ssh::CommandResult`;
- ловит timeout, network/SSH errors, validation errors.

`Ssh::CommandResult`

- value object с `successful`, `stdout`, `stderr`, `exit_code`;
- `success?` alias.

Точки внимания:

- `Shellwords.join(argv)` безопаснее ручной интерполяции, но все равно итоговая команда исполняется shell-ом на remote side;
- wrapper path из БД должен считаться privileged setting;
- SSH options дублируются в `Server::ScriptDeployer`;
- current allowlist шире, чем фактически реализованный `server/scripts/andvpn-admin`.

### Server

`Server::HealthChecker`

- проверяет SSH reachability;
- при failure ставит server `unreachable`, `ssh` service `down`;
- при success ставит server `active`, `last_seen_at`;
- дополнительно вызывает `health` wrapper command и сохраняет детали в `ServiceState`.

`Server::MetricsCollector`

- вызывает `metrics`;
- парсит JSON;
- создает `ServerMetric`;
- обновляет server status/last_seen;
- пишет `ssh` service state;
- при parse/key errors пишет audit event `server.metrics.parse_failed`.

`Server::ServiceStateChecker`

- вызывает wrapper commands для `amneziawg`, `bbr`, `xray`;
- нормализует remote statuses в `healthy/degraded/down/unknown`;
- обновляет `ServiceState`.

`Server::ObservabilityRefresher`

- оркестрирует health, metrics, service state checks;
- пишет audit event `server.refresh_observability`;
- возвращает `Result(success, message)`.

`Server::ScriptDeployer`

- проверяет SSH;
- читает локальный `server/scripts/andvpn-admin`;
- пишет его на remote path `/usr/local/sbin/andvpn-admin`;
- делает `chmod +x`.

Точка внимания: deployer bypass-ит `Ssh::Client` и напрямую держит SSH options + remote shell commands.

### VPN

`Vpn::ConfigCreator`

- строит local draft `VpnConfig`;
- sanitizes remote label;
- вызывает `create_peer` или `create_xray_client`;
- парсит remote JSON;
- нормализует payload через `RemoteConfigPayload`;
- сохраняет config;
- пишет audit success/failure.

`Vpn::ConfigSyncer`

- вызывает `list_peers` и `list_xray_clients`;
- принимает успех, если хотя бы одна команда успешна;
- нормализует каждый remote payload;
- `find_or_initialize_by(uuid)`;
- сохраняет created/updated counts;
- пишет audit success/failure.

`Vpn::RemoteConfigPayload`

- нормализует payload wrapper-а в attributes для `VpnConfig`;
- определяет `vpn_type`;
- нормализует status;
- строит default endpoint;
- переносит неизвестные ключи в metadata;
- добавляет `last_server_sync_at`.

`Vpn::AllowedIpsBuilder`

- строит full-tunnel allowed IPs с исключением CIDR;
- работает отдельно для IPv4/IPv6;
- покрыт service tests.

`Vpn::XrayClientConfigBuilder`

- строит client JSON config для Xray VLESS Reality;
- берет routing bypass domains/CIDRs из `vpn_config.vpn_server`;
- использует metadata keys `client_id`, `flow`, `reality_public_key`, `short_id`, `server_name`.

## 7. Background jobs

`CollectServerMetricsJob`

- принимает `vpn_server_id`;
- `VpnServer.find`;
- вызывает `Server::ObservabilityRefresher.call(vpn_server:)`.

Точка внимания: `ObservabilityRefresher.initialize` требует `actor:` и `ip_address:` keyword args без defaults, но `.call` имеет defaults. В Ruby такой вызов через `.call(vpn_server:)` работает, потому что class method передает defaults. При прямом `new(vpn_server:)` будет ошибка.

`PingServerJob`

- принимает `vpn_server_id`;
- `find_by`;
- no-op для missing/disabled server;
- вызывает `Server::HealthChecker` с timeout 5 секунд.

`SyncVpnStateJob`

- принимает `vpn_server_id`;
- `VpnServer.find`;
- вызывает `Vpn::ConfigSyncer.call(vpn_server:)`.

Точка внимания: jobs не задают retry/discard стратегий. Sidekiq может повторить job; текущие операции в целом должны быть idempotent, но это стоит явно зафиксировать tests/документом.

## 8. Remote wrapper script

Локальный файл: `server/scripts/andvpn-admin`.

Фактически реализованные commands:

- `health`;
- `awg_status`;
- `bbr_status`;
- `xray_status`;
- `xray_diagnostics`;
- `xray_self_test`;
- `install_xray`;
- `metrics`;
- `list_peers`;
- `create_peer`;
- `list_xray_clients`;
- `create_xray_client`;
- `revoke_peer`.

Несоответствие: Rails allowlist также содержит `activate_peer`, `disable_peer`, `render_config`, но wrapper в текущем файле их не реализует.

Wrapper делает много работы:

- читает AmneziaWG config из Docker container;
- генерирует peer keys;
- модифицирует AWG config;
- читает/пишет Xray JSON;
- генерирует Reality keys;
- рестартует Xray;
- собирает server metrics через `/proc`, `df`, `/proc/net/dev`;
- выполняет диагностику через system tools.

Точки внимания:

- wrapper - critical integration boundary, но не тестируется;
- в `create_peer` есть remote shell write с interpolated label/uuid/key values внутри `docker exec ... sh -c`;
- label валидируется Rails allowlist-ом, UUID тоже, но значения ключей приходят с remote tools;
- часть wrapper-а зависит от Docker container name `amnezia-awg2`;
- часть Xray логики зависит от systemd, xray binary и файлов `/usr/local/etc/xray/*`.

## 9. Доступы

В текущей версии нет RBAC и Pundit policies. Доступ к `/admin` контролируется только Devise:

- незалогиненный пользователь перенаправляется на вход;
- неактивный пользователь не проходит `User#active_for_authentication?`;
- любой активный пользователь получает полный доступ к admin-панели.

Точка внимания: это сознательное упрощение под модель "в системе есть только админы". Если позже появятся операторы, клиенты или Telegram self-service, RBAC придется проектировать заново.

## 10. Данные и миграции

Схема уже включает:

- `users`;
- `vpn_servers`;
- `vpn_configs`;
- `server_metrics`;
- `service_states`;
- `audit_logs`;
- `telegram_accounts`;
- `bot_commands`;
- `vpn_bypass_rules`;
- `vpn_bypass_rule_assignments`.

Полезные constraints уже есть:

- unique `users.email`;
- unique `vpn_servers.host`;
- unique `vpn_configs.uuid`;
- unique `service_states(vpn_server_id, service_name)`;
- unique `telegram_accounts.telegram_id`;
- unique `telegram_accounts.user_id`;
- unique `vpn_bypass_rule_assignments(vpn_server_id, vpn_bypass_rule_id)`;
- foreign keys для основных связей.

Точки внимания:

- `vpn_configs.allowed_ips` и `vpn_configs.endpoint` are `null: false`, но модель допускает draft без них. Это может конфликтовать при сохранении draft без remote payload;
- `vpn_configs.encrypted_private_key` существует, но фактический AmneziaWG private key хранится в `metadata["private_key"]`;
- `vpn_servers.ssh_password` и `ssh_private_key` не зашифрованы на уровне Rails-модели;
- `AuditLog` не immutable на уровне БД/модели;
- JSONB поля используются широко, но contracts для metadata не формализованы.

## 11. Frontend

UI - обычные ERB templates с Tailwind classes.

Основные views:

- admin dashboard;
- servers index/show/form/status frame;
- configs index/show/form;
- bypass rules index/form;
- audit logs index.

`ApplicationHelper` содержит:

- nav link helpers;
- status labels and badge classes;
- SSH auth labels;
- audit target label;
- bytes formatter;
- metric percent;
- sparkline SVG helpers.

Точки внимания:

- view helpers уже смешивают formatting, i18n и SVG rendering;
- dashboard/server views сами считают некоторые aggregate values;
- frontend пока почти без Stimulus-specific logic, что сохраняет простоту.

## 12. Тесты и CI

Текущие tests:

- model tests для всех основных моделей;
- controller test только для admin dashboard;
- service test для `Vpn::AllowedIpsBuilder`;
- fixtures для всех доменных таблиц.

CI:

- Brakeman;
- RuboCop;
- Rails tests + system tests;
- PostgreSQL service.

Точки внимания:

- нет tests для `Ssh::CommandRegistry`;
- нет tests для `Ssh::Client` behavior с mocked Net::SSH;
- нет tests для `Vpn::ConfigCreator`, `ConfigSyncer`, `RemoteConfigPayload`, `XrayClientConfigBuilder`;
- нет tests для `Server::*` services;
- нет request/controller tests для server/config CRUD;
- wrapper script не тестируется;
- в Gemfile есть `rspec-rails`, но проектный baseline говорит использовать `test/`; зависимость выглядит лишней, если RSpec не нужен.

## 13. Основные сценарии

### Создание VPN config

```mermaid
sequenceDiagram
  actor Admin
  participant Controller as Admin::VpnConfigsController
  participant Creator as Vpn::ConfigCreator
  participant SSH as Ssh::Client
  participant Wrapper as andvpn-admin wrapper
  participant Payload as Vpn::RemoteConfigPayload
  participant DB as PostgreSQL
  participant Audit as Audit::Recorder

  Admin->>Controller: POST /admin/vpn_configs
  Controller->>DB: find VpnServer
  Controller->>Creator: call(vpn_server, attributes, actor)
  Creator->>DB: build draft VpnConfig
  Creator->>SSH: execute(create_peer or create_xray_client)
  SSH->>Wrapper: safe command + validated args
  Wrapper-->>SSH: JSON remote config payload
  SSH-->>Creator: CommandResult
  Creator->>Payload: normalize remote payload
  Payload-->>Creator: Active Record attributes
  Creator->>DB: save VpnConfig
  Creator->>Audit: record vpn.create_config
  Audit->>DB: insert AuditLog
  Creator-->>Controller: Result
  Controller-->>Admin: redirect to config show
```

```text
Admin UI
  -> Admin::VpnConfigsController#create
  -> load VpnServer
  -> Vpn::ConfigCreator
  -> local draft VpnConfig
  -> Ssh::Client.execute(create_peer/create_xray_client)
  -> remote wrapper returns JSON
  -> Vpn::RemoteConfigPayload
  -> save VpnConfig
  -> Audit::Recorder
  -> redirect to config show
```

### Синхронизация configs

```mermaid
sequenceDiagram
  actor AdminOrJob as Admin UI or SyncVpnStateJob
  participant Syncer as Vpn::ConfigSyncer
  participant SSH as Ssh::Client
  participant Wrapper as andvpn-admin wrapper
  participant Payload as Vpn::RemoteConfigPayload
  participant DB as PostgreSQL
  participant Audit as Audit::Recorder

  AdminOrJob->>Syncer: call(vpn_server)
  Syncer->>SSH: execute(list_peers)
  SSH->>Wrapper: list_peers
  Wrapper-->>SSH: AmneziaWG configs JSON
  SSH-->>Syncer: CommandResult
  Syncer->>SSH: execute(list_xray_clients)
  SSH->>Wrapper: list_xray_clients
  Wrapper-->>SSH: Xray clients JSON
  SSH-->>Syncer: CommandResult

  loop each remote config
    Syncer->>Payload: build(remote_payload)
    Payload-->>Syncer: normalized attributes
    Syncer->>DB: find_or_initialize_by(uuid)
    Syncer->>DB: save VpnConfig
  end

  Syncer->>Audit: record vpn.sync_configs
  Audit->>DB: insert AuditLog
```

```text
Admin UI or SyncVpnStateJob
  -> Vpn::ConfigSyncer
  -> Ssh::Client.execute(list_peers)
  -> Ssh::Client.execute(list_xray_clients)
  -> normalize payloads
  -> upsert-ish find_or_initialize_by(uuid)
  -> save configs
  -> Audit::Recorder
```

### Обновление мониторинга

```mermaid
sequenceDiagram
  actor AdminOrJob as Admin UI or CollectServerMetricsJob
  participant Refresh as Server::ObservabilityRefresher
  participant Health as Server::HealthChecker
  participant Metrics as Server::MetricsCollector
  participant States as Server::ServiceStateChecker
  participant SSH as Ssh::Client
  participant Wrapper as andvpn-admin wrapper
  participant DB as PostgreSQL
  participant Audit as Audit::Recorder

  AdminOrJob->>Refresh: call(vpn_server)
  Refresh->>Health: call
  Health->>SSH: reachable? and execute(health)
  SSH->>Wrapper: health
  Wrapper-->>SSH: health JSON
  Health->>DB: update VpnServer + ServiceState

  Refresh->>Metrics: call
  Metrics->>SSH: execute(metrics)
  SSH->>Wrapper: metrics
  Wrapper-->>SSH: metrics JSON
  Metrics->>DB: create ServerMetric

  Refresh->>States: call
  States->>SSH: execute(awg_status, bbr_status, xray_status)
  SSH->>Wrapper: service status commands
  Wrapper-->>SSH: status JSON
  States->>DB: upsert ServiceState rows

  Refresh->>Audit: record server.refresh_observability
  Audit->>DB: insert AuditLog
```

```text
Admin UI or CollectServerMetricsJob
  -> Server::ObservabilityRefresher
  -> Server::HealthChecker
  -> Server::MetricsCollector
  -> Server::ServiceStateChecker
  -> ServerMetric + ServiceState + VpnServer status
  -> Audit::Recorder
```

### Ping server

```mermaid
sequenceDiagram
  actor Admin
  participant Controller as Admin::VpnServersController
  participant Job as PingServerJob
  participant Health as Server::HealthChecker
  participant SSH as Ssh::Client
  participant DB as PostgreSQL
  participant Turbo as Turbo Stream frame

  Admin->>Controller: POST /admin/vpn_servers/:id/ping
  Controller->>Job: perform_later(vpn_server.id)
  Controller-->>Turbo: render checking status frame
  Job->>DB: find VpnServer
  Job->>Health: call(vpn_server, timeout: 5)
  Health->>SSH: reachable? and execute(health)
  Health->>DB: update status and service state
  Admin->>Controller: GET /status polling
  Controller->>DB: reload VpnServer
  Controller-->>Turbo: render current status frame
```

```text
Admin UI
  -> Admin::VpnServersController#ping
  -> PingServerJob.perform_later
  -> immediate Turbo Stream status fragment
  -> later job updates VpnServer + ServiceState
  -> polling via #status returns updated fragment
```

### Download config

```mermaid
sequenceDiagram
  actor Admin
  participant Controller as Admin::VpnConfigsController
  participant Config as VpnConfig
  participant Xray as Vpn::XrayClientConfigBuilder
  participant DB as PostgreSQL

  Admin->>Controller: GET download_config
  Controller->>DB: find VpnConfig
  Controller->>Config: config_file_content
  alt AmneziaWG config
    Config-->>Controller: rendered .conf
  else Xray config
    Config->>Xray: call(vpn_config)
    Xray-->>Config: rendered JSON
    Config-->>Controller: rendered .json
  end
  Controller-->>Admin: send_data attachment
```

```text
Admin UI
  -> Admin::VpnConfigsController#download_config
  -> VpnConfig#config_file_content
  -> AmneziaWG inline .conf OR Vpn::XrayClientConfigBuilder JSON
  -> send_data
```

## 14. Refactoring candidates

### 1. Formalize remote command contract

Problem:

- Rails allowlist and shell-wrapper are separate sources of truth;
- commands in registry and wrapper currently differ;
- payload contracts are implicit.

Suggested simplification:

- create `docs/remote-wrapper-contract.md` or a Ruby contract object;
- align `Ssh::CommandRegistry::COMMANDS` with actual wrapper commands;
- add tests for allowed/unknown commands and argument validation;
- add fixture JSON examples for every command payload consumed by Rails.

### 2. Extract config rendering from `VpnConfig`

Problem:

- `VpnConfig` owns `.conf` rendering, Xray rendering delegation, QR generation and filename generation.

Suggested simplification:

- keep `config_filename` on model if desired;
- move AmneziaWG rendering to `Vpn::AmneziawgClientConfigBuilder`;
- move QR generation to `Vpn::ConfigQrCode`;
- make controller call a single facade, for example `Vpn::ClientConfigFile.build(vpn_config)`.

### 3. Reduce SSH credential duplication

Problem:

- `Ssh::Client` and `Server::ScriptDeployer` independently build SSH options.

Suggested simplification:

- extract `Ssh::ConnectionOptions.for(vpn_server, timeout:)`;
- use it in both places;
- keep host key verification mapping in one class.

### 4. Make SSH secrets safer

Problem:

- `vpn_servers.ssh_password` and `ssh_private_key` are plain text columns.

Suggested simplification:

- use Rails encrypted attributes if acceptable;
- or store references to secrets in credentials/env and keep only key identifiers in DB;
- filter sensitive params and avoid rendering raw credentials after save.

### 5. Clarify `VpnConfig` draft invariants

Problem:

- model allows pending remote provisioning without `allowed_ips`/`endpoint`;
- DB columns are `null: false`.

Suggested simplification:

- either make columns nullable and enforce presence by state;
- or always populate temporary safe values before validation;
- add tests for failed remote create and local draft behavior.

### 6. Shrink controllers through small query/read objects

Problem:

- admin controllers are still simple, but dashboard/server pages collect many view-specific records.

Suggested simplification:

- keep `DashboardData` or move to `Admin::DashboardQuery`;
- use locals/read models in views instead of broad instance variable sets;
- avoid adding generic presenter base classes until two or more pages need the same pattern.

### 7. Add service tests before larger rewrites

High-value tests:

- `Ssh::CommandRegistry`;
- `Vpn::RemoteConfigPayload`;
- `Vpn::ConfigCreator` with fake SSH client;
- `Vpn::ConfigSyncer` with fake SSH responses;
- `Server::ServiceStateChecker` status normalization;
- `Server::MetricsCollector` parse failure;
- admin controller access for anonymous and active users.

These tests will make later simplification safer than controller-level tests alone.

### 8. Decide whether Telegram is in or out for the next refactor

Problem:

- Telegram tables and models exist, but no runtime flow exists.

Suggested simplification:

- if Telegram is not next, keep models but do not add more abstractions around them;
- if Telegram is next, define the webhook/controller/job boundary before changing core VPN flows.

### 9. Separate operational admin actions by risk

Problem:

- normal CRUD, monitoring refresh, sync, deploy script and remote installs all live close together in admin UI/services.

Suggested simplification:

- classify operations:
  - read-only;
  - DB-only mutation;
  - remote safe mutation;
  - remote privileged mutation;
- add stronger audit and confirmation treatment for deploy/install/diagnostics.

### 10. Remove unused or misleading dependencies

Problem:

- `rspec-rails` is present but project tests are Minitest;
- planned Telegram/env variables exist, but no Telegram flow exists.

Suggested simplification:

- remove unused dependencies only after confirming no hidden workflow needs them;
- keep documentation explicit about planned-but-not-implemented parts.

## 15. Suggested refactoring order

1. Add characterization tests for `Ssh::CommandRegistry`, `RemoteConfigPayload`, and config builders.
2. Align command registry with wrapper script or implement missing wrapper commands.
3. Extract SSH connection options.
4. Extract AmneziaWG config builder and QR builder from `VpnConfig`.
5. Fix `VpnConfig` draft/nullability mismatch.
6. Add focused request tests for admin CRUD and destructive actions.
7. Revisit secret storage for SSH credentials.
8. Split high-risk remote operations into clearer service boundaries.

This order keeps the highest-risk integration contracts protected before moving code around.

## 16. Current risks summary

- Plain text SSH credentials in DB.
- Model-level config rendering stores private key in JSON metadata.
- Rails command allowlist and remote wrapper implementation are not synchronized.
- Remote wrapper is large, privileged and untested.
- `VpnConfig` has DB/model invariant mismatch around draft provisioning.
- Service layer has low test coverage relative to its importance.
- Any active user can perform every admin action by design.
- Audit logging failures are swallowed.
- Rack::Attack is initialized but has no throttling rules.
- Some planned domains, especially Telegram, exist only as schema/models.

## 17. What is already good

- Rails structure is conventional and easy to navigate.
- Domain tables have useful foreign keys and indexes.
- Admin access is now simple and explicit: Devise authentication only.
- SSH command names and user-controlled args go through an allowlist.
- Main remote workflows are service objects rather than controller logic.
- Jobs pass scalar IDs, not Active Record objects.
- Bypass CIDR calculation is isolated and tested.
- UI remains server-rendered and simple.
