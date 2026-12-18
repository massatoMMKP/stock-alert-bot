# Codebase Structure

**Analysis Date:** 2026-12-17

## Directory Layout

```text
stock-alert-bot/
├── .codex/                         # Locally installed GSD/Codex workflow assets
├── .planning/
│   └── codebase/                      # Generated current-state codebase map
├── .ruby-lsp/                       # Ruby language-server workspace state
├── bin/
│   └── bot                             # Executable and dependency composition root
├── config/
│   └── stocks.yml                      # Runtime stock watch-list configuration
├── lib/
│   ├── domain/
│   │   └── stock.rb                    # Stock entity and target calculations
│   ├── infrastructure/
│   │   ├── stock_config.rb              # YAML-to-domain adapter
│   │   ├── market_data/
│   │   │   ├── brapi_provider.rb        # BRAPI HTTP adapter
│   │   │   ├── market_data_errors.rb    # Market-data exception hierarchy
│   │   │   ├── market_data_provider.rb  # Market-data provider protocol
│   │   │   └── market_data_service.rb   # Provider-facing service boundary
│   │   └── notifications/
│   │       ├── notification_provider.rb # Notification provider protocol
│   │       ├── notification_service.rb  # Alert formatting/delegation
│   │       └── telegram_provider.rb     # Telegram HTTP adapter
│   └── use_cases/
│       └── check_stock_target.rb       # Single-stock application workflow
├── spec/
│   ├── domain/                         # Domain unit specs
│   ├── infrastructure/                  # Configuration and adapter/service specs
│   │   ├── market_data/
│   │   └── notifications/
│   ├── use_cases/                      # Application workflow specs
│   └── spec_helper.rb                  # Shared RSpec configuration
├── .rspec                           # RSpec command-line defaults
├── Gemfile                          # Direct Ruby dependency declaration
└── Gemfile.lock                     # Resolved dependency versions and platforms
```

## Directory Purposes

**`bin/`:**
- Purpose: Hold executable process entry points.
- Contains: A Ruby script that assembles concrete dependencies and starts one monitoring pass.
- Key files: `bin/bot`.

**`config/`:**
- Purpose: Hold non-secret runtime inputs tracked with the application.
- Contains: The YAML list of stocks, purchase prices, and percentage targets.
- Key files: `config/stocks.yml`.

**`lib/domain/`:**
- Purpose: Hold business entities and calculations that remain independent of I/O mechanisms.
- Contains: Plain Ruby domain classes.
- Key files: `lib/domain/stock.rb`.

**`lib/use_cases/`:**
- Purpose: Hold application workflows that coordinate domain behavior and injected boundaries.
- Contains: Command-like classes exposing public workflow methods such as `#call`.
- Key files: `lib/use_cases/check_stock_target.rb`.

**`lib/infrastructure/`:**
- Purpose: Adapt configuration files and external systems into application-facing objects.
- Contains: YAML loaders, service boundaries, provider protocols, concrete HTTP providers, and provider-specific errors.
- Key files: `lib/infrastructure/stock_config.rb`.

**`lib/infrastructure/market_data/`:**
- Purpose: Isolate quote-source access and market-data errors.
- Contains: `MarketDataProvider`, `MarketDataService`, `BrapiProvider`, and the market-data exception hierarchy.
- Key files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/market_data/market_data_service.rb`.

**`lib/infrastructure/notifications/`:**
- Purpose: Isolate message formatting/delivery and delivery-provider access.
- Contains: `NotificationProvider`, `NotificationService`, and `TelegramProvider`.
- Key files: `lib/infrastructure/notifications/notification_service.rb`, `lib/infrastructure/notifications/telegram_provider.rb`.

**`spec/`:**
- Purpose: Mirror runtime boundaries with isolated RSpec examples.
- Contains: Unit-style specs for the domain, use case, configuration adapter, services, and concrete providers.
- Key files: `spec/spec_helper.rb`, `spec/use_cases/check_stock_target_spec.rb`.

## Key File Locations

**Entry Points:**
- `bin/bot`: Runtime executable and concrete dependency composition root.
- `.rspec`: Test-runner entry configuration that loads `spec_helper`.

**Configuration:**
- `config/stocks.yml`: Tracked stock watch list and target inputs.
- `Gemfile`: Direct gem dependencies.
- `Gemfile.lock`: Locked dependency graph and Bundler version.
- `spec/spec_helper.rb`: RSpec expectations, mocks, and shared-context behavior.

**Core Logic:**
- `lib/domain/stock.rb`: Percentage and absolute-price target evaluation.
- `lib/use_cases/check_stock_target.rb`: Price lookup and conditional notification decision.
- `lib/infrastructure/stock_config.rb`: YAML mapping into domain objects.
- `lib/infrastructure/market_data/brapi_provider.rb`: BRAPI request and response translation.
- `lib/infrastructure/notifications/telegram_provider.rb`: Telegram request and response translation.

**Testing:**
- `spec/domain/stock_spec.rb`: Stock target behavior.
- `spec/use_cases/check_stock_target_spec.rb`: Application decision flow.
- `spec/infrastructure/stock_config_spec.rb`: YAML mapping behavior.
- `spec/infrastructure/market_data/`: Market-data service and provider behavior.
- `spec/infrastructure/notifications/`: Notification service and provider behavior.

## Naming Conventions

**Files:**
- Use lowercase snake_case Ruby filenames matching the top-level class or module: `check_stock_target.rb` defines `CheckStockTarget`.
- Name provider adapters `<service>_provider.rb`: `brapi_provider.rb`, `telegram_provider.rb`.
- Name service boundaries `<capability>_service.rb`: `market_data_service.rb`, `notification_service.rb`.
- Name specs after the implementation with `_spec.rb`: `lib/domain/stock.rb` maps to `spec/domain/stock_spec.rb`.
- Keep executable names extensionless under `bin/`: `bin/bot`.

**Directories:**
- Use lowercase snake_case capability names: `market_data/`, `use_cases/`.
- Mirror `lib/` subtrees under `spec/` for the same architectural concern.
- Group concrete providers beside their protocol and service rather than in a generic adapters directory.

## Where to Add New Code

**New Business Rule:**
- Primary code: Add behavior to an existing entity in `lib/domain/` or create a focused snake_case file there.
- Tests: Mirror the file beneath `spec/domain/`.
- Constraint: Do not read environment variables, YAML, or make HTTP calls from `lib/domain/`.

**New Application Workflow:**
- Primary code: Add a command-like class under `lib/use_cases/`.
- Tests: Add the matching `_spec.rb` under `spec/use_cases/`.
- Wiring: Require and construct it in `bin/bot` or a new executable in `bin/`.
- Dependency pattern: Accept collaborators through keyword arguments and call behavioral interfaces rather than concrete adapters.

**New Market Data Provider:**
- Implementation: Add `<provider>_provider.rb` under `lib/infrastructure/market_data/` and implement `MarketDataProvider#price_for`.
- Tests: Add `<provider>_provider_spec.rb` under `spec/infrastructure/market_data/` with an injected HTTP client.
- Wiring: Select the provider only in the composition root `bin/bot`.
- Errors: Reuse or extend `lib/infrastructure/market_data/market_data_errors.rb` for stable application-facing failures.

**New Notification Provider:**
- Implementation: Add `<provider>_provider.rb` under `lib/infrastructure/notifications/` and implement `NotificationProvider#send_message`.
- Tests: Add `<provider>_provider_spec.rb` under `spec/infrastructure/notifications/`.
- Wiring: Inject it into `NotificationService` from `bin/bot`.

**New Configuration Field:**
- Source: Add the non-secret value to `config/stocks.yml`.
- Mapping: Fetch and pass it in `lib/infrastructure/stock_config.rb`.
- Domain: Accept and apply it in the appropriate class under `lib/domain/`.
- Tests: Cover mapping in `spec/infrastructure/stock_config_spec.rb` and behavior in the matching domain/use-case spec.

**New Component/Module:**
- Implementation: Place protocols with the capability they abstract under `lib/infrastructure/<capability>/`.
- Naming: Match a top-level CamelCase constant to a snake_case filename.
- Loading: Add an explicit `require_relative` from the direct consumer or composition root; no autoloading is available.

**Utilities:**
- Shared helpers: No general-purpose utilities directory exists. Keep private helpers in the owning class until at least two architectural concerns require the same behavior; then create a narrowly named module under the layer that owns the policy.

## Special Directories

**`.codex/`:**
- Purpose: Local GSD workflow, skill, agent, hook, and model assets used by Codex.
- Generated: Yes, by the local GSD installer.
- Committed: No; currently untracked.

**`.planning/`:**
- Purpose: GSD project planning and generated codebase reference documents.
- Generated: Yes, by GSD workflows and mapper agents.
- Committed: No tracked files are present at analysis time.

**`.ruby-lsp/`:**
- Purpose: Ruby language-server workspace state.
- Generated: Yes.
- Committed: No.

**`config/`:**
- Purpose: Version-controlled runtime watch-list configuration.
- Generated: No.
- Committed: Yes.
- Constraint: Keep secrets in environment variables read by `bin/bot`, not in `config/stocks.yml`.

**`spec/`:**
- Purpose: RSpec test suite mirroring production architecture.
- Generated: No, except the initial boilerplate in `spec/spec_helper.rb`.
- Committed: Yes.

---

*Structure analysis: 2026-12-17*
