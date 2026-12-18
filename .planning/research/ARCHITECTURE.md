# Architecture Research

**Domain:** Plain-Ruby financial price alert bot
**Researched:** 2026-12-17
**Confidence:** HIGH

## Standard Architecture

### System Overview

```text
┌───────────────────────────────────────────────────────────────┐
│ Process boundary / composition root                           │
│ `bin/bot`: ENV + paths + concrete adapters + exit status      │
└──────────────────────────────┬────────────────────────────────┘
                               │ constructs and invokes
┌──────────────────────────────▼────────────────────────────────┐
│ Application layer                                             │
│                                                               │
│  MonitorStocks ──one stock at a time──▶ CheckStockTarget       │
│       │                                      │                │
│       │ outcomes/errors                       ├─ quote port     │
│       ▼                                      ├─ notifier port  │
│  run summary + logs                          └─ alert state    │
└──────────────┬───────────────────────────────┬────────────────┘
               │ evaluates                    │ injected ports
┌──────────────▼───────────────┐  ┌────────────▼─────────────────┐
│ Domain                       │  │ Infrastructure adapters       │
│ Stock + one target policy    │  │ StockConfig / BRAPI / Telegram│
│ validation + target decision │  │ JSON alert state / Logger     │
└──────────────────────────────┘  └────────────┬─────────────────┘
                                              │
                                  BRAPI API / Telegram API / disk

External scheduler ── starts one bounded run ──▶ `bin/bot`
Run lock          ── prevents overlapping runs ─▶ process boundary
```

The recommended evolution is a small layered monolith, not a worker platform. `bin/bot` remains the only composition root, `MonitorStocks` becomes the multi-stock application workflow, and `CheckStockTarget` remains the single-stock workflow. Domain rules stay independent of YAML, HTTP, persistence, logging, and scheduling.

### Component Responsibilities

| Component | Responsibility | Typical Implementation |
|-----------|----------------|------------------------|
| `bin/bot` | Read environment, load validated configuration, construct collaborators, acquire the run lock, invoke one run, and translate the summary into an exit status | Thin executable with explicit `require_relative` and constructor injection |
| `StockConfig` | Parse and validate the entire YAML document before any external side effect; report stock/path context in errors | Existing YAML adapter extended with explicit configuration errors |
| `MonitorStocks` | Iterate all validated stocks, isolate expected operational failures per stock, record outcomes, and return a run summary | New synchronous use case under `lib/use_cases/` |
| `CheckStockTarget` | Fetch one quote, evaluate the stock's configured target, suppress an already-reported alert, notify, and persist success | Existing use case extended through injected behavioral collaborators |
| `Stock` | Own normalized target inputs and answer one unambiguous `target_reached?` question | Existing plain Ruby entity; initially enforce exactly one target type |
| Market-data boundary | Return a normalized price or raise a provider-independent market-data error | Existing service/provider seam and expanded error hierarchy |
| Notification boundary | Deliver an alert or raise a stable notification error | Existing service/provider seam; Telegram details stay in the adapter |
| Alert-state store | Answer whether a target event was reported and record it only after successful delivery | Small interface with a JSON-file adapter for the initial single-process deployment |
| Logger | Emit redacted run, stock, outcome, and failure events at stable severity levels | Inject Ruby `Logger` configured in `bin/bot` |
| Run lock | Ensure scheduled invocations cannot mutate alert state concurrently | Non-blocking `File#flock` around the complete run, or scheduler-native equivalent |
| External scheduler | Decide when to start a new one-shot process | cron/system scheduler/deployment platform; not a `sleep` loop inside domain/application code |

## Recommended Project Structure

```text
bin/
└── bot                                      # composition, run lock, exit status
config/
└── stocks.yml                               # non-secret stock and target inputs
var/                                         # ignored runtime data; created at deploy/run time
├── alert_state.json                         # persisted notification state
└── bot.lock                                 # overlap-prevention lock
lib/
├── domain/
│   └── stock.rb                             # validation and unified target decision
├── use_cases/
│   ├── check_stock_target.rb                # one-stock workflow and idempotency decision
│   └── monitor_stocks.rb                    # multi-stock isolation and run summary
└── infrastructure/
    ├── stock_config.rb                      # YAML validation/mapping
    ├── market_data/
    │   ├── market_data_errors.rb            # stable provider-independent errors
    │   ├── market_data_service.rb            # retained boundary; policy only if needed
    │   └── brapi_provider.rb                # HTTP/schema translation
    ├── notifications/
    │   ├── notification_errors.rb           # stable delivery errors
    │   ├── notification_service.rb           # formatting and delivery boundary
    │   └── telegram_provider.rb             # Telegram translation
    └── alert_state/
        ├── alert_state_store.rb             # `reported?` / `mark_reported`
        └── json_file_alert_state_store.rb   # initial durable adapter
spec/
├── domain/                                  # mirrors domain behavior
├── use_cases/                               # MonitorStocks and CheckStockTarget outcomes
└── infrastructure/                          # config, provider, and state-adapter contracts
```

### Structure Rationale

- **Keep the existing layers:** the current dependency direction is sound; this milestone needs one orchestration use case and one persistence capability, not a reorganization.
- **`use_cases/monitor_stocks.rb`:** iteration, per-stock rescue, and run aggregation are application policy and should leave `bin/bot`.
- **`infrastructure/alert_state/`:** filesystem serialization and locking are I/O details. The application sees only the two operations required for duplicate suppression.
- **`var/`:** mutable state must be separate from tracked configuration and ignored by Git. Its location should be configurable for deployment, while tests use a temporary path.
- **No generic `services/`, `repositories/`, or `utils/`:** add a directory only for an observed capability. Do not introduce a container, event bus, job framework, or database in this milestone.
- **No immediate target-class hierarchy:** first enforce a single configured target and expose one `Stock#target_reached?`. Extract `PercentageTarget`/`AbsoluteTarget` only if coexistence or a third target mode makes the entity branch difficult to understand.

## Architectural Patterns

### Pattern 1: Application Runner with Per-Item Failure Isolation

**What:** `MonitorStocks` owns the collection workflow. It calls the single-stock use case once per item, rescues only known operational errors around that call, logs an outcome, and continues. Configuration/domain validation occurs before the loop and unknown programming errors still fail the run.

**When to use:** As soon as more than one stock is processed and one provider failure must not block later stocks.

**Trade-offs:** Preserves simple synchronous execution and makes the full run unit-testable. It deliberately does not add concurrency; total runtime remains linear, which is appropriate until measured rate/latency data justifies batching or bounded workers.

**Example:**

```ruby
class MonitorStocks
  def initialize(check_stock:, logger:)
    @check_stock = check_stock
    @logger = logger
  end

  def call(stocks)
    outcomes = stocks.map do |stock|
      monitor(stock)
    end

    summarize(outcomes)
  end

  private

  def monitor(stock)
    @check_stock.call(stock)
  rescue MarketDataError, NotificationError => error
    @logger.error(event: "stock_failed", ticker: stock.ticker,
                  error: error.class.name)
    :failed
  end
end
```

The exact logger argument format may be a redacted string or JSON; the architectural rule is stable fields and no credentials, response bodies, or request URIs.

### Pattern 2: Error Translation at the Adapter Boundary

**What:** Concrete providers translate transport, HTTP, parsing, and schema failures into a small stable hierarchy before errors enter the application layer. The hierarchy should distinguish at least not-found, transient/unavailable, and invalid-response failures when behavior differs; it must not expose BRAPI exception types to `MonitorStocks`.

**When to use:** For every external I/O adapter. The application rescues stable capability errors, while invalid startup configuration and unexpected code defects remain fatal.

**Trade-offs:** Adds explicit rescue/translation code and tests in adapters, but prevents the runner from knowing `JSON::ParserError`, socket classes, or provider response formats. Avoid a catch-all `rescue StandardError` in `MonitorStocks`; it would misclassify bugs as recoverable stock failures.

**Example:**

```ruby
def price_for(ticker)
  response = fetch_response(build_uri(ticker))
  raise_for_status(response)
  extract_price(response.body)
rescue JSON::ParserError, KeyError, TypeError => error
  raise InvalidMarketDataResponseError, error.message
rescue Timeout::Error, SocketError => error
  raise MarketDataUnavailableError, error.message
end
```

Messages propagated upward must be sanitized. Provider-specific details may be retained as exception causes for tests/diagnostics without logging secrets.

### Pattern 3: Durable Idempotency at the Side-Effect Boundary

**What:** Define an alert key from the ticker plus the normalized target definition (type and value). `CheckStockTarget` checks the store after a target is reached, sends only when the key is unreported, and records the key only after Telegram confirms success. State survives process restarts. Changing the configured target changes the key and permits a new alert.

**When to use:** Before periodic scheduling; otherwise every run above the threshold repeats the same notification.

**Trade-offs:** A JSON file is transparent and sufficient for one host/process, but it does not provide distributed transactions. Telegram delivery followed by a failed state write can produce a duplicate on the next run; this is honest at-least-once delivery, not exactly-once. A run lock plus write-to-temporary-file and rename prevents overlapping local writers and partially written state. Move to SQLite only if concurrent writers, richer query/history requirements, or state volume actually appear.

**Example:**

```ruby
return :not_reached unless stock.target_reached?(current_price)

key = stock.alert_key
return :already_reported if @alert_state.reported?(key)

@notifier.notify(stock, current_price)
@alert_state.mark_reported(key)
:alerted
```

The initial restart/re-arm policy should be **once per configured target definition**, surviving restarts. Do not re-arm merely because price later falls below the threshold unless that behavior is explicitly added and tested as a separate domain requirement.

### Pattern 4: One-Shot Process Scheduled Externally

**What:** Keep one invocation bounded: validate, acquire lock, run all stocks, summarize, exit. Configure frequency in the deployment scheduler, not with an infinite Ruby loop.

**When to use:** For a small unattended bot without an existing application server or worker runtime.

**Trade-offs:** The scheduler becomes a deployment concern, but process restart, timing, and failure observation remain simpler. An in-process `sleep` loop would require signal handling, reload policy, drift management, and supervision without improving domain behavior.

## Data Flow

### Monitoring Run Flow

```text
[External scheduler]
        ↓
[`bin/bot`: read ENV and paths]
        ↓
[StockConfig: parse + validate all stocks] ──invalid──▶ fail before side effects
        ↓
[Acquire non-blocking run lock] ──busy──▶ log skipped overlap + exit
        ↓
[MonitorStocks]
        ↓ for each stock
[CheckStockTarget]
        ├──▶ [MarketDataService] ──▶ [BrapiProvider] ──▶ BRAPI
        ├──▶ [Stock#target_reached?]
        ├──▶ [AlertStateStore#reported?]
        ├──▶ [NotificationService] ──▶ [TelegramProvider] ──▶ Telegram
        └──▶ [AlertStateStore#mark_reported] (only after confirmed delivery)
        ↓
[Outcome: not_reached / already_reported / alerted / failed]
        ↓
[Run summary + redacted logs + exit status]
```

### State Management

```text
Normalized target definition
  ticker + target type + normalized target value
                    ↓
              stable alert key
                    ↓
   [JSON alert-state adapter under process lock]
       ├── reported?(key) → Boolean
       └── mark_reported(key) → durable replace
```

The state file is runtime data, not configuration and not source-controlled. Corrupt or unwritable state must be a visible operational failure; silently treating corruption as empty state would resend every alert.

### Key Data Flows

1. **Startup validation:** Parse and validate the complete YAML structure, ticker format, positive numeric values, duplicate tickers, and exactly one target type before constructing the runnable object graph.
2. **Target evaluation:** BRAPI numeric output is normalized at the market-data boundary; the domain receives a decimal-compatible price and applies the one configured target rule. Prefer `BigDecimal` or integer minor units before relying on exact monetary thresholds.
3. **Operational failure:** A provider adapter translates its failure; `MonitorStocks` catches the stable capability error for that stock, records `:failed`, and advances. Unknown exceptions escape to expose defects.
4. **Notification commit:** A reached target checks state, delivers, and only then records success. A delivery error leaves state unchanged so a later run can retry.
5. **Observability:** `MonitorStocks` emits run start/end, per-stock outcome, duration, and sanitized error class/message. The composition root maps a summary containing failures to a documented degraded/failure exit code.

## Dependency-Aware Build Order

1. **Behavior-preserving BRAPI spec refactor:** complete the already-selected first task; it changes no architecture and establishes a clean baseline.
2. **Input and target semantics:** specify validation, exact threshold arithmetic, and the rule for both target fields. Recommended initial rule: exactly one of percentage or absolute target is required; reject both/neither. Expose one domain decision method.
3. **Stable integration errors:** normalize BRAPI transport/HTTP/JSON/schema failures and add a stable notification error. This gives orchestration a safe rescue boundary.
4. **`MonitorStocks` extraction:** move iteration out of `bin/bot`, isolate only the known errors per stock, and return explicit outcomes/summary. Keep execution sequential.
5. **Observability and process contract:** inject `Logger`, add redacted event fields and run summary, and define exit statuses while the runner is still stateless.
6. **Alert idempotency:** define the stable alert key, add the store contract and JSON adapter, persist only after confirmed delivery, and test corruption/write failures.
7. **Scheduling and overlap prevention:** add the process lock, document/configure the external interval, and run the already-idempotent one-shot command periodically.

This order prevents scheduling from amplifying duplicate notifications, and prevents `MonitorStocks` from rescuing unstable provider-specific exceptions.

## Scaling Considerations

| Scale | Architecture Adjustments |
|-------|--------------------------|
| 1-100 watched assets on one host | Keep one process, sequential calls, JSON state, external scheduler, finite HTTP timeouts, and a run lock |
| Hundreds to low thousands of assets | Measure run duration and provider limits first; prefer BRAPI-supported batching or a rate limiter before threads; move state to SQLite if writes/history or lock contention become material |
| Multiple hosts or high-volume tenants | Replace the local lock/state file with a transactional shared store, define claim/delivery state, add bounded workers and provider-aware rate limiting; this is outside the present project scope |

### Scaling Priorities

1. **First bottleneck:** sequential HTTP latency and provider rate limits. Measure per-provider latency/error counts, then batch or add bounded concurrency without changing use-case/domain boundaries.
2. **Second bottleneck:** local file state under multiple writers. Move the existing `AlertStateStore` implementation to SQLite/shared storage rather than changing the application workflow.

## Anti-Patterns

### Anti-Pattern 1: Rescue Everything in the Stock Loop

**What people do:** `rescue StandardError` for each stock and continue.

**Why it's wrong:** Configuration defects, coding bugs, and invariant violations are hidden as provider outages; unattended runs appear healthy while logic is broken.

**Do this instead:** Validate before the loop and rescue only stable operational error families. Let unexpected exceptions fail loudly after logging a sanitized process-level failure.

### Anti-Pattern 2: Schedule Before Idempotency

**What people do:** Add cron or an internal loop while alerts remain level-triggered and stateless.

**Why it's wrong:** Every interval above the threshold sends another Telegram message, creating alert fatigue and making retries unsafe.

**Do this instead:** Define the alert identity and durable restart policy first, then schedule the one-shot process.

### Anti-Pattern 3: Mark an Alert Before Delivery

**What people do:** Persist `reported` before calling Telegram.

**Why it's wrong:** A Telegram failure permanently suppresses an alert that was never delivered.

**Do this instead:** Mark only after confirmed delivery and document the small duplicate window if state persistence subsequently fails.

### Anti-Pattern 4: Put Scheduling, Logging, or Persistence in `Stock`

**What people do:** Let the domain entity read time, files, environment variables, or send messages.

**Why it's wrong:** Target rules become coupled to runtime infrastructure and difficult to test deterministically.

**Do this instead:** Keep `Stock` limited to validated values and target decisions; inject I/O collaborators into application workflows.

### Anti-Pattern 5: Build Framework-Like Ports for Every Object

**What people do:** Add abstract base classes, repositories, event buses, factories, and containers before a second implementation exists.

**Why it's wrong:** Indirection obscures this small program's behavior and conflicts with its educational/KISS constraints.

**Do this instead:** Use Ruby duck typing at real I/O seams. A dedicated interface is justified for market data, notification, and alert state; inject `Logger` directly and keep summary values simple.

## Integration Points

### External Services

| Service | Integration Pattern | Notes |
|---------|---------------------|-------|
| BRAPI | Synchronous adapter behind `price_for(ticker)` | Validate/escape ticker, set finite timeouts, normalize status/JSON/schema/transport failures, never log the authorization header |
| Telegram | Synchronous adapter behind notification delivery | Treat HTTP 200 plus API acceptance as success; redact bot-token URI and chat credentials; persist alert state only afterward |
| Filesystem | JSON alert-state adapter plus process lock | Runtime path must be configurable and ignored by Git; write a temporary file then replace; corruption is an explicit error |
| Scheduler | One-shot process invocation | Interval belongs to deployment configuration; prevent overlapping runs and preserve stdout/stderr plus exit status |

### Internal Boundaries

| Boundary | Communication | Notes |
|----------|---------------|-------|
| `bin/bot` ↔ `MonitorStocks` | Direct call returning run summary | Composition root owns concrete choices and exit-code mapping, not stock iteration |
| `MonitorStocks` ↔ `CheckStockTarget` | One synchronous call per stock | Runner owns continuation policy; single-stock use case owns quote/decision/delivery sequence |
| `CheckStockTarget` ↔ `Stock` | `target_reached?(current_price)` and stable alert identity | No provider, persistence, or scheduler knowledge in domain |
| `CheckStockTarget` ↔ market data | `price_for(ticker)` or stable market-data error | Concrete BRAPI/JSON/socket details terminate at adapter boundary |
| `CheckStockTarget` ↔ alert state | `reported?(key)` / `mark_reported(key)` | Mark only after successful notification; initial policy survives restarts |
| `MonitorStocks` ↔ logger | `info` / `warn` / `error` with stable redacted fields | Tests inject a spy; no custom logging framework is needed |

## Sources

- Existing repository map: `.planning/codebase/ARCHITECTURE.md`, `.planning/codebase/STRUCTURE.md`, and `.planning/codebase/CONCERNS.md` (direct evidence, HIGH confidence)
- [Ruby 3.4 `Logger` documentation](https://docs.ruby-lang.org/en/3.4/Logger.html) — timestamps, severity levels, IO output, formatter support, and rotation (official, HIGH confidence)
- [Ruby 3.4 `File` documentation](https://docs.ruby-lang.org/en/3.4/File.html) — file creation, rename, and `File#flock` capabilities (official, HIGH confidence)
- [Ruby 3.4 `JSON` documentation](https://docs.ruby-lang.org/en/3.4/JSON.html) — safe parsing and generation for the initial local state adapter (official, HIGH confidence)
- [Ruby `BigDecimal` documentation](https://docs.ruby-lang.org/en/3.3/BigDecimal.html) — decimal arithmetic avoids binary floating-point surprises in threshold comparisons (official, HIGH confidence; 3.3 page used because the 3.4 index did not expose a dedicated page in search)

---
*Architecture research for: Stock Alert Bot*
*Researched: 2026-12-17*
