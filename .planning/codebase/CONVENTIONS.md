# Coding Conventions

**Analysis Date:** 2026-12-17

## Naming Patterns

**Files:**
- Use lowercase `snake_case.rb` names that match the primary class or module: `lib/domain/stock.rb`, `lib/use_cases/check_stock_target.rb`, and `lib/infrastructure/notifications/telegram_provider.rb`.
- Mirror the implementation path under `spec/` and append `_spec.rb`: `lib/infrastructure/market_data/brapi_provider.rb` maps to `spec/infrastructure/market_data/brapi_provider_spec.rb`.
- Name provider interfaces and implementations by responsibility: `MarketDataProvider` in `lib/infrastructure/market_data/market_data_provider.rb` and `BrapiProvider` in `lib/infrastructure/market_data/brapi_provider.rb`.

**Functions:**
- Use `snake_case` for methods: `price_for` in `lib/infrastructure/market_data/market_data_service.rb`, `send_message` in `lib/infrastructure/notifications/telegram_provider.rb`, and `build_stock` in `lib/infrastructure/stock_config.rb`.
- Add `?` to boolean query methods: `target_reached?` and `price_target_reached?` in `lib/domain/stock.rb`.
- Use `call` for the use-case entry method, as in `lib/use_cases/check_stock_target.rb`.
- Keep internal helpers private below a `private` marker, as with `fetch_response` in `lib/infrastructure/market_data/brapi_provider.rb` and `validate_response` in `lib/infrastructure/notifications/telegram_provider.rb`.

**Variables:**
- Use descriptive `snake_case` locals and parameters: `current_price`, `purchase_price`, `target_percentage`, and `http_client` across `lib/`.
- Store constructor dependencies in matching instance variables: `@provider` in `lib/infrastructure/market_data/market_data_service.rb`, `@http_client` in `lib/infrastructure/market_data/brapi_provider.rb`, and `@notifier` in `lib/use_cases/check_stock_target.rb`.
- Use keyword arguments for constructors, including optional defaults where appropriate: `Stock#initialize` in `lib/domain/stock.rb` and `BrapiProvider#initialize` in `lib/infrastructure/market_data/brapi_provider.rb`.

**Types:**
- Use `CamelCase` for classes and modules: `Stock`, `CheckStockTarget`, `NotificationService`, and `MarketDataProvider` in their corresponding files under `lib/`.
- Use `SCREAMING_SNAKE_CASE` for immutable service endpoints: `API_URL` in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Name domain-specific exceptions with an `Error` suffix: `MarketDataError`, `StockNotFoundError`, and `TelegramProvider::APIError` in `lib/infrastructure/`.

## Code Style

**Formatting:**
- No automatic formatter is configured; no `.rubocop.yml` or formatter dependency is present in `Gemfile` or `Gemfile.lock`.
- Follow the existing two-space indentation used throughout `lib/`, `spec/`, and `bin/bot`.
- Use double quotes for ordinary Ruby strings and interpolation, as in `lib/infrastructure/notifications/notification_service.rb`; single quotes appear only inside the `format('%.2f', current_price)` expression in that file.
- Split multiline constructor calls, hashes, and chained RSpec expectations one argument or call per line, following `lib/infrastructure/notifications/telegram_provider.rb` and `spec/infrastructure/notifications/telegram_provider_spec.rb`.
- Separate logical sections with blank lines: requires, class declaration, constants, public methods, `private`, and helper methods, as demonstrated in `lib/infrastructure/market_data/brapi_provider.rb`.

**Linting:**
- No lint tool or lint command is configured in `Gemfile`, `.rspec`, or the repository root.
- Treat the established Ruby layout in `lib/` and the passing RSpec suite in `spec/` as the current style guardrails; do not claim RuboCop enforcement until it is explicitly added.

## Import Organization

**Order:**
1. Require Ruby standard-library dependencies with `require`, such as `net/http`, `json`, `uri`, `yaml`, and `tempfile` in `lib/infrastructure/` and `spec/infrastructure/stock_config_spec.rb`.
2. Require the RSpec helper first in spec files with `require "spec_helper"`, as every `spec/**/*_spec.rb` does.
3. Load project files with explicit `require_relative` paths, as in `lib/infrastructure/stock_config.rb` and all files under `spec/`.

**Path Aliases:**
- No path aliases, autoloader, or framework loader is configured. Use `require_relative` from the consuming file and keep the path aligned with the `lib/` hierarchy.
- The `.rspec` file adds `spec_helper` automatically via `--require spec_helper`; specs still require it explicitly, and new specs should follow that repository convention.

## Error Handling

**Patterns:**
- Define integration-specific exception classes near the adapter boundary: market-data errors live in `lib/infrastructure/market_data/market_data_errors.rb`, while Telegram errors are nested in `TelegramProvider` in `lib/infrastructure/notifications/telegram_provider.rb`.
- Validate external HTTP status before parsing response data and raise a descriptive exception containing the status code, following both provider implementations under `lib/infrastructure/`.
- Translate low-level parsing failures into provider-level errors: `JSON::ParserError` becomes `TelegramProvider::APIError` in `lib/infrastructure/notifications/telegram_provider.rb`.
- Use `Hash#fetch` when required configuration or response keys must exist, as in `lib/infrastructure/stock_config.rb` and `lib/infrastructure/market_data/brapi_provider.rb`.
- Use guard clauses for early exits and failures: `return unless` in `lib/use_cases/check_stock_target.rb`, `return ... unless @token` in `lib/infrastructure/market_data/brapi_provider.rb`, and `raise ... unless` in provider validation.

## Logging

**Framework:** Standard output only; no logging framework is configured.

**Patterns:**
- User-facing progress is printed with `puts` only at the executable boundary in `bin/bot`.
- Domain, use-case, service, and provider classes under `lib/` do not log. Keep business logic free of console output; add operational messages at the entry point unless a dedicated logger is introduced.

## Comments

**When to Comment:**
- Production files under `lib/` rely on small methods and descriptive names rather than inline comments. Continue to comment only when intent cannot be expressed through naming and structure.
- The long comments in `spec/spec_helper.rb` are generated RSpec configuration guidance, not a production-code convention.

**JSDoc/TSDoc:**
- Not applicable to this Ruby project. No YARD/RDoc annotations are used in `lib/`; keep public APIs understandable through class, method, and keyword-argument names.

## Function Design

**Size:** Keep methods focused on one operation. Current public methods are short: orchestration in `CheckStockTarget#call` (`lib/use_cases/check_stock_target.rb`), delegation in `MarketDataService#price_for` (`lib/infrastructure/market_data/market_data_service.rb`), and message formatting in `NotificationService#notify` (`lib/infrastructure/notifications/notification_service.rb`). Extract response transport and validation to private helpers in adapters.

**Parameters:** Prefer explicit keyword arguments for object construction and positional arguments for the small public operations established by interfaces, such as `price_for(ticker)` and `send_message(message)` in `lib/infrastructure/market_data/market_data_provider.rb` and `lib/infrastructure/notifications/notification_provider.rb`.

**Return Values:** Return domain values directly (`BrapiProvider#price_for` returns a numeric price), delegate and preserve provider return values in services, and use an implicit `nil` early return when no action is required in `CheckStockTarget#call` (`lib/use_cases/check_stock_target.rb`). Predicate methods in `lib/domain/stock.rb` return booleans from comparisons.

## Module Design

**Exports:** Ruby constants are declared at top level for domain objects, services, use cases, provider modules, and most errors. Include provider contract modules in concrete adapters, as `BrapiProvider` includes `MarketDataProvider` and `TelegramProvider` includes `NotificationProvider` under `lib/infrastructure/`.

**Barrel Files:** Not used. There is no aggregate loader; require each dependency explicitly from its concrete path. `bin/bot` serves as the composition root and requires every runtime component it wires.

---

*Convention analysis: 2026-12-17*
