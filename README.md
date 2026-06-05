# AndVPN

Rails-монолит для администрирования VPN-сервера по blueprint из `ANDVPN_BLUEPRINT.md`.

## Запуск

```bash
cp .env.example .env
docker compose up --build
```

После старта приложение доступно на `http://localhost:3000`.

Compose поднимает:

- `web` - Rails + Hotwire + Tailwind;
- `worker` - Sidekiq;
- `postgres` - PostgreSQL 16;
- `redis` - Redis 7.

Для реальных секретов используй `.env.example` как шаблон. Секреты VPN/Telegram не должны попадать в код.

## Интеграция с реальным VPN-сервером

Приложение не исполняет shell-команды VPN напрямую. Все операции идут через SSH wrapper на сервере:

```text
$VPN_SERVER_COMMAND_WRAPPER <action> [args...]
```

Минимально нужны actions:

- `health`
- `metrics`
- `awg_status`
- `bbr_status`
- `xray_status`
- `list_peers`
- `create_peer <uuid> <label>`

`list_peers` должен возвращать JSON-массив или объект с ключом `configs`, где у каждого peer есть как минимум `uuid`, `label`, `allowed_ips`, `endpoint` и `status`.

Первый admin создается через seed:

```bash
docker compose exec web bin/rails db:seed
```

По умолчанию используется `admin@andvpn.local` / `ChangeMe123!`; значения можно переопределить через `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME`.

## Локальная проверка без Docker

```bash
bundle install
yarn install
yarn build
yarn build:css
bin/rails test
```

Дальнейшая реализация идет по этапам из `IMPLEMENTATION_ROADMAP.md`.
