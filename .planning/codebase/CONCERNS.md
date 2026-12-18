# Codebase Concerns

**Analysis Date:** 2026-12-17

## Tech Debt

**Incomplete absolute-price target path:**
- Issue: `Stock` accepts `target_price` and exposes `#price_target_reached?`, but configuration never loads that value and the use case always checks the percentage target.
- Files: `lib/domain/stock.rb`, `lib/infrastructure/stock_config.rb`, `lib/use_cases/check_stock_target.rb`, `config/stocks.yml`
- Impact: An absolute target cannot be configured or evaluated through the running bot even though the domain API suggests that it is supported.
- Fix approach: Define whether percentage and absolute targets are alternatives or can coexist, load `target_price` in `StockConfig`, validate the selected target, and route `CheckStockTarget` through the intended domain policy.

**No domain input validation:**
- Issue: `Stock` accepts zero or negative purchase prices, missing targets, arbitrary ticker strings, and non-numeric prices without validation.
- Files: `lib/domain/stock.rb`, `lib/infrastructure/stock_config.rb`
- Impact: A zero purchase price raises `ZeroDivisionError`; invalid numeric or ticker data can fail later with low-context Ruby exceptions or create malformed API requests.
- Fix approach: Validate ticker format, positive numeric prices, and the presence of at least one valid target at construction or configuration boundaries; raise explicit domain/configuration errors.

**Floating-point money calculations:**
- Issue: Purchase prices, current prices, and percentage calculations use `Float` values.
- Files: `lib/domain/stock.rb`, `config/stocks.yml`, `lib/infrastructure/notifications/notification_service.rb`
- Impact: Binary floating-point rounding can change behavior at exact thresholds and can produce inconsistent monetary calculations as target rules become more complex.
- Fix approach: Parse money as `BigDecimal` or integer cents, define an explicit rounding policy, and keep formatting separate from comparison logic.

**Thin pass-through service abstractions:**
- Issue: `MarketDataService` and `NotificationService` mostly delegate to providers, while provider contracts are modules whose default methods fail only at runtime.
- Files: `lib/infrastructure/market_data/market_data_service.rb`, `lib/infrastructure/market_data/market_data_provider.rb`, `lib/infrastructure/notifications/notification_service.rb`, `lib/infrastructure/notifications/notification_provider.rb`
- Impact: The extra layers add indirection without centralizing resilience, validation, or error translation, and invalid collaborators are accepted until a call is made.
- Fix approach: Either give services explicit orchestration/resilience responsibilities or inject providers directly; use verifying doubles and contract tests to make provider expectations executable.

**Entrypoint owns all composition and iteration:**
- Issue: Dependency wiring, stock iteration, progress output, and process-level failure behavior are all embedded in the top-level script.
- Files: `bin/bot`
- Impact: The complete execution flow is hard to test, and adding scheduling, per-stock isolation, structured logging, or alternate delivery mechanisms requires editing the script.
- Fix approach: Extract an application runner that receives configuration, use case, and output collaborators; keep `bin/bot` limited to environment parsing, composition, and exit status.

**Missing repository operating documentation and ignore policy:**
- Issue: No tracked `README.md`, `.gitignore`, or Ruby version file defines setup, execution, required environment variable names, generated files, or the supported runtime.
- Files: `Gemfile`, `Gemfile.lock`, `bin/bot`, `.rspec`
- Impact: Local setup is not reproducible, accidental addition of editor/generated/secret-bearing files is easier, and runtime compatibility is implicit.
- Fix approach: Add `README.md`, `.gitignore`, and `.ruby-version`; document `bundle install`, `bundle exec rspec`, `ruby bin/bot`, and required environment variable names without secret values.

## Known Bugs

**The advertised executable cannot be executed directly:**
- Symptoms: Running `./bin/bot` fails with `permission denied` despite the shebang.
- Files: `bin/bot`
- Trigger: Invoke `./bin/bot`; the tracked Git mode is `100644`, not executable.
- Workaround: Run `ruby bin/bot` until the executable bit is committed.

**Absolute-target check crashes when no absolute target exists:**
- Symptoms: `Stock#price_target_reached?` raises `ArgumentError` because it compares a numeric current price with `nil`.
- Files: `lib/domain/stock.rb`, `lib/infrastructure/stock_config.rb`
- Trigger: Build a stock through the current YAML configuration path, then call `price_target_reached?`.
- Workaround: Do not call `price_target_reached?` unless `target_price` was supplied explicitly.

**One external-service failure stops all remaining stocks:**
- Symptoms: A BRAPI HTTP error, malformed response, configuration error, or Telegram failure escapes the loop and terminates the process.
- Files: `bin/bot`, `lib/use_cases/check_stock_target.rb`, `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`
- Trigger: Process any failing stock before another configured stock.
- Workaround: Reorder or retry the run after correcting the failing stock/service; there is no per-stock recovery in the current runner.

**Malformed successful BRAPI responses leak implementation exceptions:**
- Symptoms: Invalid JSON raises `JSON::ParserError`; missing `results` or `regularMarketPrice` raises `KeyError` instead of a market-data-specific error.
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/market_data/market_data_errors.rb`
- Trigger: Receive HTTP 200 with malformed JSON or a response body whose schema differs from the expected keys.
- Workaround: None in the application; the upstream response must match the expected schema.

## Security Considerations

**No repository-level secret exclusion policy:**
- Risk: Local environment files, logs, or tool state containing API credentials can be staged accidentally because no project `.gitignore` defines exclusions.
- Files: `bin/bot`, repository root
- Current mitigation: Runtime credentials are read from environment variables in `bin/bot`; no credential values are stored in the tracked application files inspected.
- Recommendations: Add a restrictive `.gitignore`, provide a value-free example environment file if desired, and add secret scanning in CI before accepting changes.

**Ticker values are interpolated into an authenticated URL:**
- Risk: Unvalidated ticker text can alter the BRAPI request path or query while the authorization header is attached.
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/stock_config.rb`, `config/stocks.yml`
- Current mitigation: The scheme and host are constant and stock input currently comes from a local YAML file.
- Recommendations: Enforce the accepted BRAPI ticker character set and construct the path from an escaped segment before attaching the credential.

**Telegram credential appears in the request URI:**
- Risk: Telegram's required bot-token URL format can expose the token if full request URIs are later logged by diagnostics, proxies, or exception reporting.
- Files: `lib/infrastructure/notifications/telegram_provider.rb`
- Current mitigation: The application does not currently log request URIs or exception objects.
- Recommendations: Keep HTTP debug output disabled in production, redact bot-token path segments in future logging/telemetry, and rotate the token if a URI is exposed.

**External response sizes and content are trusted:**
- Risk: The providers parse complete remote response bodies without explicit size limits or schema/type validation.
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`
- Current mitigation: Both integrations use fixed HTTPS endpoints.
- Recommendations: Use configured HTTP clients with bounded reads/timeouts, validate parsed response types and required fields, and translate violations to typed provider errors.

## Performance Bottlenecks

**Sequential market-data requests:**
- Problem: Every configured stock performs its network lookup and possible notification before the next stock begins.
- Files: `bin/bot`, `lib/use_cases/check_stock_target.rb`
- Cause: A synchronous `stocks.each` loop uses blocking `Net::HTTP` calls.
- Improvement path: Preserve provider rate limits while adding bounded concurrency or batch quote retrieval; isolate each stock's result so one slow request does not stall unrelated work.

**No explicit network timeout or retry policy:**
- Problem: Slow or transient BRAPI and Telegram calls can make a run take a long time or fail immediately without controlled recovery.
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`
- Cause: Providers call `Net::HTTP` class helpers directly and cannot configure open/read/write timeouts, retry count, or backoff.
- Improvement path: Inject configured HTTP client adapters with finite timeouts; retry only safe/transient failures with capped exponential backoff and jitter.

**Repeated YAML parsing per process invocation:**
- Problem: Configuration is parsed on every run.
- Files: `lib/infrastructure/stock_config.rb`, `bin/bot`
- Cause: The bot is a one-shot command with no persistent configuration cache.
- Improvement path: No change is needed at the current scale; if converted into a long-running scheduler, load once and implement explicit reload behavior.

## Fragile Areas

**BRAPI response parsing:**
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/market_data/market_data_errors.rb`
- Why fragile: It assumes string HTTP status codes, valid JSON, a hash root, a `results` array, and a `regularMarketPrice` field with an immediately usable numeric type.
- Safe modification: Add schema checks and typed error translation before changing response handling; preserve token and tokenless request expectations.
- Test coverage: `spec/infrastructure/market_data/brapi_provider_spec.rb` covers success, authorization, non-200, and empty results, but not invalid JSON, missing keys, wrong types, transport exceptions, timeouts, or escaped tickers.

**Telegram response handling:**
- Files: `lib/infrastructure/notifications/telegram_provider.rb`
- Why fragile: Success is defined only by status `"200"` and truthiness of `data["ok"]`; transport exceptions and unexpected JSON shapes pass outside a consistent integration error boundary.
- Safe modification: Keep all Telegram-specific failures behind `TelegramProvider::APIError`, preserve credential redaction, and add timeout/transport handling before adding retries.
- Test coverage: `spec/infrastructure/notifications/telegram_provider_spec.rb` covers accepted, HTTP-error, rejected, and invalid-JSON responses, but not network exceptions, unexpected body types, timeouts, or redaction behavior.

**Threshold comparison and notification semantics:**
- Files: `lib/domain/stock.rb`, `lib/use_cases/check_stock_target.rb`, `lib/infrastructure/notifications/notification_service.rb`
- Why fragile: The threshold uses raw floating-point comparison and every invocation above the target sends a new alert; no crossing-event or deduplication state exists.
- Safe modification: Specify whether alerts are level-triggered or crossing-triggered, adopt precise numeric representation, and add persistence/idempotency before changing the comparison.
- Test coverage: `spec/domain/stock_spec.rb` covers only simple above/below examples; `spec/use_cases/check_stock_target_spec.rb` covers one reached and one unreached percentage case, with no repeated-run, boundary-rounding, invalid-value, or absolute-target scenarios.

**Configuration loading:**
- Files: `lib/infrastructure/stock_config.rb`, `config/stocks.yml`
- Why fragile: Required keys rely on generic `KeyError`, YAML root/collection types are assumed, duplicate tickers are accepted, and target-price support is omitted.
- Safe modification: Validate the full parsed structure, report file and stock context in errors, reject duplicates or define merge behavior, and construct domain objects only after normalization.
- Test coverage: `spec/infrastructure/stock_config_spec.rb` checks only a valid file and ticker list; malformed YAML, absent keys, wrong types, duplicates, empty lists, invalid numeric values, and missing files are untested.

## Scaling Limits

**Per-stock external call model:**
- Current capacity: Not measured; each stock requires one sequential BRAPI request and may require one sequential Telegram request.
- Limit: Runtime and exposure to provider rate limits grow linearly with the number of entries in `config/stocks.yml`.
- Scaling path: Add provider-aware batching where BRAPI supports it, bounded concurrency, rate limiting, and metrics around latency/error rates in `bin/bot` or an extracted runner.

**No alert state store:**
- Current capacity: The process retains no state between invocations.
- Limit: It cannot suppress duplicates, track last-seen prices, prove delivery, or resume a partially failed run.
- Scaling path: Introduce a small persistence boundary keyed by ticker and target event; keep it behind an interface so local and production storage can differ.

**Single-process one-shot execution:**
- Current capacity: One local process reads one YAML file and performs one pass.
- Limit: There is no built-in scheduling, worker isolation, health signal, or coordinated handling of concurrent runs.
- Scaling path: First extract an application runner from `bin/bot`; then place it behind an external scheduler or worker system with overlap prevention and observable exit states.

## Dependencies at Risk

**Unpinned Ruby runtime:**
- Risk: `Gemfile` and the repository do not state a supported Ruby version, while `Gemfile.lock` records only the platform and Bundler version.
- Impact: Contributors or deployments can use incompatible Ruby/stdlib behavior without a clear compatibility contract.
- Migration plan: Add a Ruby constraint to `Gemfile`, commit `.ruby-version`, and verify the supported version in CI.

**Direct dependence on `Net::HTTP` class helpers:**
- Risk: Static helper calls make timeout, connection reuse, retry, instrumentation, and response-size controls awkward.
- Impact: Both external integrations inherit implicit transport behavior and require test doubles that mirror global class APIs.
- Migration plan: Wrap `Net::HTTP` in a small injected adapter configured per service, then keep provider tests at the adapter boundary.

**No automated dependency or vulnerability checks:**
- Risk: `Gemfile.lock` can age without a CI signal for vulnerable or unsupported gems/runtime components.
- Impact: Security and compatibility issues are discovered manually.
- Migration plan: Add CI that runs `bundle exec rspec`, a Ruby dependency audit, and controlled update automation against `Gemfile.lock`.

## Missing Critical Features

**Idempotent alert delivery:**
- Problem: Every run with a price above the percentage target sends the same alert again.
- Blocks: Safe frequent scheduling and useful production notifications without alert fatigue.
- Files: `lib/use_cases/check_stock_target.rb`, `lib/infrastructure/notifications/notification_service.rb`, `bin/bot`

**Operational observability:**
- Problem: The bot prints only a pre-request progress line and has no structured success/failure logging, metrics, run summary, or stable exit-code policy.
- Blocks: Diagnosing provider failures, measuring delivery reliability, and operating unattended runs.
- Files: `bin/bot`, `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`

**Automated execution pipeline:**
- Problem: No tracked CI or scheduling/deployment configuration exists for testing or running the bot.
- Blocks: Repeatable validation on changes and unattended stock monitoring.
- Files: `Gemfile`, `.rspec`, `bin/bot`

**Complete absolute-price target integration:**
- Problem: Absolute target behavior exists only as an isolated `Stock` method and unit examples.
- Blocks: Configuring and using a fixed-price alert through the application.
- Files: `lib/domain/stock.rb`, `lib/infrastructure/stock_config.rb`, `lib/use_cases/check_stock_target.rb`, `spec/domain/stock_spec.rb`

## Test Coverage Gaps

**Application entrypoint:**
- What's not tested: Dependency composition, environment-variable failures, configuration loading, multi-stock iteration, per-stock failure behavior, output, and exit status.
- Files: `bin/bot`
- Risk: The unit suite can pass while the executable wiring or real invocation is broken.
- Priority: High

**Domain validation and exact boundaries:**
- What's not tested: Zero/negative purchase prices, absent targets, invalid current prices, floating-point boundary behavior, and calling absolute-target logic without a target.
- Files: `lib/domain/stock.rb`, `spec/domain/stock_spec.rb`
- Risk: Invalid configuration creates runtime arithmetic/comparison failures or incorrect alert decisions.
- Priority: High

**Provider transport and schema failures:**
- What's not tested: Timeouts, DNS/socket/TLS errors, invalid/missing BRAPI fields, unexpected Telegram shapes, and retry/redaction behavior.
- Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`, `spec/infrastructure/market_data/brapi_provider_spec.rb`, `spec/infrastructure/notifications/telegram_provider_spec.rb`
- Risk: Real external-service failures bypass the intended typed errors and terminate the run.
- Priority: High

**Configuration rejection paths:**
- What's not tested: Missing files/keys, malformed YAML, wrong root or list types, duplicate tickers, empty configuration, invalid values, and absolute targets.
- Files: `lib/infrastructure/stock_config.rb`, `spec/infrastructure/stock_config_spec.rb`
- Risk: Operator mistakes fail with generic errors or silently create unusable stock objects.
- Priority: High

**End-to-end orchestration:**
- What's not tested: Loading a stock, obtaining a quote, evaluating the target, formatting an alert, and delivering it through composed adapters in one flow.
- Files: `lib/infrastructure/stock_config.rb`, `lib/use_cases/check_stock_target.rb`, `lib/infrastructure/notifications/notification_service.rb`, `bin/bot`
- Risk: Contract mismatches between individually tested units remain undetected.
- Priority: Medium

**Provider interface contracts:**
- What's not tested: Shared behavioral contracts for market-data and notification provider implementations.
- Files: `lib/infrastructure/market_data/market_data_provider.rb`, `lib/infrastructure/notifications/notification_provider.rb`, `spec/infrastructure/market_data/market_data_service_spec.rb`, `spec/infrastructure/notifications/notification_service_spec.rb`
- Risk: A new provider can include the module yet violate return/error semantics without failing a common contract suite.
- Priority: Medium

---

*Concerns audit: 2026-12-17*
