<!-- refreshed: 2026-12-17 -->
# Architecture

**Analysis Date:** 2026-12-17

## System Overview

```text
┌─────────────────────────────────────────────────────────────┐
│                Executable / Composition Root                │
│                         `bin/bot`                           │
└─────────────────────────────┬───────────────────────────────┘
                              │
           ┌──────────────────┴─────────────────┐
           │                                     │
           ▼                                     ▼
┌──────────────────────────┐   ┌──────────────────────────────┐
│ Configuration Adapter    │   │ Application Use Case         │
│ `StockConfig`            │   │ `CheckStockTarget`           │
└────────────┬─────────────┘   └──────────────┬───────────────┘
             │                              │
             ▼                    ┌─────────────┴────────────┐
┌──────────────────────────┐  │                          │
│ Domain Entity            │  ▼                          ▼
│ `Stock`                  │  ┌─────────────────┐  ┌───────────────┐
└──────────────────────────┘  │ Market Data     │  │ Notification  │
                              │ service/provider │  │ service/provider│
                              └────────┬────────┘  └───────┬───────┘
                                       │                  │
                                       ▼                  ▼
                              ┌──────────────────────────┐
                              │ BRAPI API / Telegram API │
                              └──────────────────────────┘
```

## Component Responsibilities

| Component | Responsibility | File |
|-----------|----------------|------|
| Composition root | Loads dependencies and configuration, constructs adapters and services, then processes configured stocks sequentially | `bin/bot` |
| Stock | Holds a ticker and target inputs and evaluates percentage or absolute-price thresholds | `lib/domain/stock.rb` |
| CheckStockTarget | Coordinates one price lookup and conditionally sends one notification | `lib/use_cases/check_stock_target.rb` |
| StockConfig | Converts YAML stock entries into `Stock` domain objects | `lib/infrastructure/stock_config.rb` |
| MarketDataService | Provides the market-data boundary used by the use case and delegates to an injected provider | `lib/infrastructure/market_data/market_data_service.rb` |
| MarketDataProvider | Defines the provider protocol through `#price_for` | `lib/infrastructure/market_data/market_data_provider.rb` |
| BrapiProvider | Implements market-price retrieval over BRAPI HTTP and translates response failures to domain-specific exceptions | `lib/infrastructure/market_data/brapi_provider.rb` |
| NotificationService | Formats a stock alert and delegates delivery to an injected provider | `lib/infrastructure/notifications/notification_service.rb` |
| NotificationProvider | Defines the provider protocol through `#send_message` | `lib/infrastructure/notifications/notification_provider.rb` |
| TelegramProvider | Sends notifications through Telegram HTTP and validates Telegram responses | `lib/infrastructure/notifications/telegram_provider.rb` |

## Pattern Overview

**Overall:** Small layered application with dependency-injected ports and adapters

**Key Characteristics:**
- `bin/bot` is the sole composition root; it creates concrete infrastructure objects and injects them inward.
- `CheckStockTarget` depends on behavioral collaborators (`price_for`, `notify`) instead of concrete provider classes.
- External APIs are isolated behind service/provider pairs under `lib/infrastructure/`.
- The domain model has no HTTP, YAML, environment, or notification dependencies.
- Files are loaded explicitly with `require_relative`; there is no framework autoloader or application namespace.

## Layers

**Executable Layer:**
- Purpose: Assemble the object graph and run the stock-checking loop.
- Location: `bin/bot`
- Contains: Environment reads, configuration path resolution, concrete dependency selection, and console progress output.
- Depends on: `StockConfig`, both service/provider pairs, and `CheckStockTarget`.
- Used by: A shell or process runner invoking the executable directly.

**Application Layer:**
- Purpose: Express the stock target checking workflow without knowing HTTP or serialization details.
- Location: `lib/use_cases/check_stock_target.rb`
- Contains: `CheckStockTarget#call`.
- Depends on: Injected market-data and notification collaborators and the public `Stock` interface.
- Used by: `bin/bot` and `spec/use_cases/check_stock_target_spec.rb`.

**Domain Layer:**
- Purpose: Represent a configured stock and calculate whether a target has been reached.
- Location: `lib/domain/stock.rb`
- Contains: `Stock`, percentage calculation, percentage-target evaluation, and absolute-price evaluation.
- Depends on: Ruby core numeric behavior only.
- Used by: `StockConfig`, `CheckStockTarget`, notification formatting, and domain/use-case specs.

**Infrastructure Layer:**
- Purpose: Read external configuration and adapt HTTP APIs to small application-facing protocols.
- Location: `lib/infrastructure/`
- Contains: YAML loading, provider protocols, delegating services, concrete BRAPI and Telegram adapters, and API error types.
- Depends on: Ruby standard-library `yaml`, `net/http`, `json`, and `uri`, plus `Stock` for configuration mapping.
- Used by: `bin/bot`; concrete classes are tested under `spec/infrastructure/`.

## Data Flow

### Primary Stock Monitoring Path

1. `bin/bot` resolves `config/stocks.yml` and calls `StockConfig#load` (`bin/bot:10`).
2. `StockConfig` parses YAML and builds one `Stock` per entry (`lib/infrastructure/stock_config.rb:9`).
3. `bin/bot` reads Telegram and BRAPI credentials from the environment and constructs the provider/service graph (`bin/bot:13`).
4. The executable loops through stocks and calls `CheckStockTarget#call` once for each (`bin/bot:29`).
5. `CheckStockTarget` requests a price through `MarketDataService#price_for` (`lib/use_cases/check_stock_target.rb:8`).
6. `MarketDataService` delegates to `BrapiProvider#price_for` (`lib/infrastructure/market_data/market_data_service.rb:6`).
7. `BrapiProvider` issues an authenticated BRAPI request when a token exists, validates status, parses JSON, and returns `regularMarketPrice` (`lib/infrastructure/market_data/brapi_provider.rb:17`).
8. `CheckStockTarget` asks `Stock#target_reached?` to evaluate the configured percentage threshold (`lib/use_cases/check_stock_target.rb:10`).
9. When reached, `NotificationService#notify` formats the alert and calls `TelegramProvider#send_message` (`lib/infrastructure/notifications/notification_service.rb:6`).
10. `TelegramProvider` posts to Telegram and validates both HTTP status and the JSON `ok` flag (`lib/infrastructure/notifications/telegram_provider.rb:19`).

### Configuration Flow

1. `config/stocks.yml` supplies `ticker`, `purchase_price`, and `target_percentage` for each stock.
2. `StockConfig#load` uses `YAML.safe_load_file` and requires a top-level `stocks` collection.
3. `StockConfig#build_stock` fetches each required field and creates a `Stock`.
4. Missing keys or malformed YAML propagate as parser/key errors; this layer does not normalize them.

### Provider Substitution Flow

1. A provider implements the protocol declared by `MarketDataProvider` or `NotificationProvider`.
2. The provider is injected into `MarketDataService` or `NotificationService` through a keyword constructor.
3. The application use case receives the service, preserving provider independence at the use-case boundary.

**State Management:**
- Runtime state is held in short-lived object instance variables and local variables.
- Stock definitions are loaded fresh from `config/stocks.yml` for each process run.
- There is no database, cache, job state, retry state, or persisted notification history.

## Key Abstractions

**Stock Entity:**
- Purpose: Encapsulate target calculations for one ticker.
- Examples: `lib/domain/stock.rb`, `spec/domain/stock_spec.rb`.
- Pattern: Domain entity initialized through keyword arguments.

**Market Data Port:**
- Purpose: Expose a stable `price_for(ticker)` operation independently of the external quote source.
- Examples: `lib/infrastructure/market_data/market_data_provider.rb`, `lib/infrastructure/market_data/market_data_service.rb`.
- Pattern: Ruby module as an explicit interface plus constructor injection.

**Notification Port:**
- Purpose: Expose `send_message(message)` independently of the delivery channel.
- Examples: `lib/infrastructure/notifications/notification_provider.rb`, `lib/infrastructure/notifications/notification_service.rb`.
- Pattern: Ruby module as an explicit interface plus constructor injection.

**HTTP Adapters:**
- Purpose: Translate application calls into provider-specific HTTP requests and translate provider responses into values or exceptions.
- Examples: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`.
- Pattern: Adapter with an injectable `Net::HTTP`-compatible client.

## Entry Points

**Bot Executable:**
- Location: `bin/bot`
- Triggers: Direct process execution through its Ruby shebang or `ruby bin/bot`.
- Responsibilities: Load files, read required environment variables, load YAML configuration, wire concrete implementations, print lookup progress, and process every configured stock.

**RSpec Test Runner:**
- Location: `.rspec`
- Triggers: `bundle exec rspec`.
- Responsibilities: Load `spec/spec_helper.rb` and discover specs under `spec/`.

## Architectural Constraints

- **Threading:** Execution is synchronous and single-threaded; the `stocks.each` loop in `bin/bot` waits for every BRAPI lookup and possible Telegram request before advancing.
- **Global state:** Concrete classes and modules are top-level constants; API base URLs and error classes are also global constants. There is no mutable application singleton.
- **Circular imports:** Not detected. Dependencies point from the executable toward infrastructure/application/domain, while infrastructure configuration alone imports the domain entity.
- **Loading:** Use explicit `require_relative` statements. New runtime files must be added to the composition root or required by their direct consumer because no autoloader exists.
- **Process lifecycle:** One invocation performs one pass through configuration and exits; scheduling or continuous polling must be supplied outside this codebase.
- **Dependency direction:** Keep `lib/domain/` independent of `lib/infrastructure/`; place external I/O behind injected collaborators rather than importing concrete adapters into use cases.

## Anti-Patterns

### Absolute Target Exists Outside the Active Workflow

**What happens:** `Stock#price_target_reached?` and the optional `target_price` constructor input exist, but `StockConfig` never loads `target_price` and `CheckStockTarget` only calls `target_reached?`.
**Why it's wrong:** The public domain API suggests absolute-price alerts are supported even though configured production execution cannot reach that behavior.
**Do this instead:** Either wire `target_price` through `lib/infrastructure/stock_config.rb` and define the choice of target strategy in `lib/use_cases/check_stock_target.rb`, or remove the unused path from `lib/domain/stock.rb` until the workflow supports it.

### Composition Root Owns Iteration and Presentation

**What happens:** `bin/bot` both builds dependencies and implements stock iteration plus console output.
**Why it's wrong:** The full run cannot be exercised as one application service without executing the script, and alternative schedulers must duplicate orchestration.
**Do this instead:** Keep object construction in `bin/bot`, but move multi-stock orchestration into an application-layer class under `lib/use_cases/` with an injected output/logger when that workflow grows.

### Service Wrappers Add No Policy

**What happens:** `MarketDataService#price_for` delegates directly to the provider, while `NotificationService` adds only formatting before delegation.
**Why it's wrong:** Extra layers can obscure which abstraction owns policy if they remain pass-through indefinitely.
**Do this instead:** Put cross-provider policy such as retries, normalization, or message formatting in these services; otherwise inject the provider port directly into `CheckStockTarget` and keep one clear boundary.

## Error Handling

**Strategy:** Concrete adapters validate provider responses and raise typed exceptions; the composition root does not rescue, retry, or continue after failures.

**Patterns:**
- BRAPI non-200 responses raise `MarketDataError`, and empty quote results raise `StockNotFoundError` from `lib/infrastructure/market_data/market_data_errors.rb`.
- Telegram non-200 responses, rejected messages, and invalid JSON raise `TelegramProvider::APIError` from `lib/infrastructure/notifications/telegram_provider.rb`.
- JSON structure errors, YAML errors, missing environment variables, and network exceptions propagate unchanged.
- Because `bin/bot` has no per-stock rescue, one exception stops the remaining stock loop.

## Cross-Cutting Concerns

**Logging:** `bin/bot` writes one Portuguese progress line per ticker with `puts`; no structured logger exists.
**Validation:** YAML keys use `fetch`, HTTP status and selected response fields are checked, and target inputs are not type- or range-validated.
**Authentication:** `bin/bot` obtains `BRAPI_TOKEN`, `TELEGRAM_BOT_TOKEN`, and `TELEGRAM_CHAT_ID` from `ENV.fetch`; adapters apply them to outgoing requests.

---

*Architecture analysis: 2026-12-17*
