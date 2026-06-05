# AGENTS.md

## Role

You are working in a Ruby on Rails monolith. Write boring, idiomatic, maintainable Rails code. Prefer Rails conventions, the existing project shape, and the active linters over personal style.

## Project Baseline

- Ruby: `3.4.2` from `.ruby-version`.
- Rails: `7.2.x`; do not use Rails 8.x-only APIs unless the task explicitly upgrades Rails.
- App style: server-rendered Rails with Hotwire, Stimulus, Tailwind, PostgreSQL, Redis, Sidekiq, Devise, Pundit, Rack::Attack, and SSH-based VPN operations.
- Lint baseline: `.rubocop.yml` inherits `rubocop-rails-omakase`. Treat RuboCop output as the source of truth for formatting and style.
- Existing tests are under `test/`. Do not introduce a parallel testing style or new test framework without an explicit request.

## Source Of Truth

- Follow the official Rails Guides and Rails API docs for framework behavior.
- Follow the Ruby Style Guide, Rails Style Guide, and RuboCop/RuboCop Rails cops for code style.
- Follow the Rails Doctrine in spirit: convention over configuration, integrated Rails defaults, clear domain code, and minimal custom framework code.
- When guidance conflicts, prefer this order: explicit user request, existing app behavior, project config, Rails docs/API, RuboCop config, community style guides.

## Working Rules

- Inspect nearby files before editing. Match local naming, controller structure, service boundaries, partial naming, and test style.
- Keep changes scoped to the requested behavior. Do not refactor unrelated code while implementing a feature or fix.
- Preserve user changes in a dirty worktree. Never revert or overwrite unrelated modifications.
- Prefer small, cohesive changes with tests. Avoid speculative abstractions.
- Add dependencies only when the framework or existing gems do not solve the problem cleanly.
- Never commit secrets, credentials, tokens, private keys, `.env` contents, production data, or generated sensitive configs.

## Ruby Style

- Use idiomatic Ruby with clear names, simple control flow, and small methods.
- Let RuboCop format code. Do not fight `rubocop-rails-omakase` without a project-specific reason.
- Prefer guard clauses when they reduce nesting.
- Prefer keyword arguments for option-heavy APIs.
- Prefer `Time.current`, `Date.current`, and Rails time helpers over system time APIs.
- Use `presence`, `blank?`, `present?`, `fetch`, `dig`, safe navigation, and Enumerable methods when they make intent clearer.
- Avoid monkey patches, global mutable state, hidden side effects, and clever metaprogramming.
- Avoid rescuing broad exceptions unless the boundary genuinely needs it; log or re-raise with useful context.

## Rails Architecture

- Keep Rails conventions first: conventional folders, names, inflections, RESTful controllers, standard callbacks, and Rails helpers.
- Controllers should authorize, load records, validate/permit input, call domain code, and choose a response. Keep business rules out of controllers.
- Models should own validations, associations, scopes, query composition, and domain invariants that belong to persisted records.
- Use service objects for multi-step workflows, external I/O, SSH interactions, Sidekiq orchestration, or operations spanning several models.
- Keep service objects explicit: small public API, dependency injection where useful, no hidden controller/session coupling.
- Avoid adding generic base classes, concerns, or DSLs unless at least two concrete call sites benefit immediately.

## Active Record

- Write reversible migrations. Include indexes, foreign keys, null constraints, and defaults when they express real invariants.
- Keep schema changes compatible with existing data. Use backfills carefully and avoid long locks when the table may be large.
- Use transactions around multi-record writes that must succeed or fail together.
- Avoid SQL string interpolation. Use Active Record query APIs, bound parameters, `sanitize_sql_like`, or Arel where appropriate.
- Avoid N+1 queries. Use `includes`, `preload`, `eager_load`, counters, or aggregate queries intentionally.
- For bulk work, use `find_each`, `in_batches`, `insert_all`, `upsert_all`, or `update_all` when callbacks/validations are intentionally not needed.
- Do not use callbacks for network calls, SSH commands, or irreversible side effects. Put those in jobs/services.

## Controllers, Routes, Views

- Prefer RESTful routes and standard action names. Add custom routes only when the domain action is genuinely non-CRUD.
- Use strong parameters. In Rails 7.2 code, use `require`/`permit`; do not use Rails 8 `params.expect` until the app is upgraded.
- Use Pundit for authorization in admin and domain controllers. Keep authorization checks visible and tested.
- Use redirects for successful mutations unless Turbo Stream behavior is explicitly needed.
- Keep ERB templates mostly declarative. Move formatting and repeated view logic to helpers or partials.
- Escape user-provided content by default. Use `html_safe` only for content produced by trusted sanitizers or controlled helpers.
- Keep Stimulus controllers small and behavior-focused. Do not duplicate server-side authorization or validation logic in JavaScript.

## Security

- Treat admin, VPN, SSH, Telegram, and billing-like flows as security-sensitive.
- Never shell-interpolate user input. For SSH/server commands, use the existing command wrapper/registry patterns and explicit argument lists.
- Keep CSRF protection, secure redirects, CSP, filtered parameters, Devise protections, Pundit policies, and Rack::Attack rules intact.
- Use least privilege in policies and controllers. Default to deny when behavior is ambiguous.
- Do not log secrets, raw tokens, passwords, private keys, generated VPN credentials, or full config payloads.
- Use Brakeman findings seriously; fix true positives or document why a finding is not applicable.

## Background Jobs

- Jobs must be idempotent or safe to retry. Sidekiq can run jobs more than once.
- Pass record IDs and simple scalar arguments to jobs, not Active Record objects.
- Re-load records inside jobs and handle missing records explicitly.
- Keep retries, scheduling, and error logging intentional. Avoid swallowing failures silently.

## Tests

- Add or update tests for behavior changes, bug fixes, policies, models, services, jobs, and controller flows.
- Keep tests deterministic. Avoid real network, SSH, Redis timing assumptions, and wall-clock dependence.
- Prefer focused model/service tests for domain rules and integration/controller tests for request behavior.
- Add regression tests for bug fixes before or alongside the fix when practical.
- Use fixtures or simple setup consistent with the existing `test/` suite.

## Verification Commands

- Ruby syntax/checks: `bundle exec rubocop`
- Security scan: `bundle exec brakeman`
- Full Rails test suite: `bin/rails test`
- Targeted Rails test: `bin/rails test path/to/test_file.rb`
- JavaScript build: `yarn build`
- CSS build: `yarn build:css`

Run the narrowest useful verification during development, then broaden when the change affects shared behavior, security, persistence, or user-facing flows. If verification cannot be run, state why.

## Frontend And Hotwire

- Keep UI changes consistent with existing Rails views and Tailwind classes.
- Prefer server-rendered HTML and Turbo updates over custom client state unless the interaction is genuinely client-side.
- Use semantic HTML, accessible labels, buttons for actions, links for navigation, and clear focus states.
- Keep copy concise and user-facing text localized when the surrounding flow is localized.

## Documentation

- Update README or inline docs only when setup, commands, environment variables, external service behavior, or public APIs change.
- Comments should explain non-obvious decisions, security constraints, or external protocol details. Do not narrate obvious code.
