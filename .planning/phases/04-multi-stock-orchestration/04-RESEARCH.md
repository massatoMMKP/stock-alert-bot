# Phase 4: Multi-Stock Orchestration - Technical Research

**Researched:** 2026-12-28
**Scope:** MON-01 through MON-06; no implementation performed

## User Constraints (from CONTEXT.md)

### Locked Decisions
- A log is diagnostic, never alert-suppression state. Represent and test `already alerted` through an injected decision boundary, but do not claim cross-run suppression before Phase 6.
- Present ticker, quote/delivery failure category, and a normalized safe reason; never raw provider material or credentials.
- On an unexpected error, preserve already-emitted outcome lines, stop later work, propagate the exception and backtrace, and omit the final summary.
- CLI outcomes are in English. Timestamped logs and exit-code policy are Phase 5; durable alert persistence is Phase 6.

### The Agent's Discretion
- Result object names and suppression-boundary shape; exact safe wording and checked-count definition.

## Summary

The current executable already checks stocks sequentially, but the loop and progress output live in `bin/bot`, `CheckStockTarget#call` returns `nil` below target and the notifier's return value after an alert, and any provider failure aborts the loop. Phase 3 supplies two distinct, provider-independent error roots: `MarketDataError` and `NotificationError`. A focused orchestration use case can therefore isolate only those known errors, classify them by stage, and leave all other exceptions untouched.

The lowest-complexity path is to make the single-stock use case return an explicit success outcome; let `MonitorStocks` own ordered iteration, narrow rescues, per-stock result collection, and totals; and let `bin/bot` format each result and the final report. To keep earlier results visible if a later programming error stops the run, `MonitorStocks` should publish each completed stock result to an injected callback (or equivalent observer) as it goes, while returning the completed report only after the loop finishes. The callback must not contain console or provider logic.

No new gem or external provider is needed. The current offline RSpec suite passes: `bundle exec rspec` → 156 examples, 0 failures (2026-12-28).

## Existing Architecture and Integration Points

| File | Current contract | Phase 4 implication |
|------|------------------|---------------------|
| `bin/bot` | Loads config, constructs providers and services, loops stocks, prints Portuguese progress, returns `0` or configuration `1`. | Remove collection iteration; compose `MonitorStocks`, present per-stock outcomes and summary; leave exit-policy changes for Phase 5. |
| `lib/use_cases/check_stock_target.rb` | Quotes one stock, checks target, optionally notifies; return is implicit. | Return stable explicit success statuses such as below-target, alerted, and already-alerted; preserve provider error propagation. |
| `lib/infrastructure/stock_config.rb` | Returns ordered valid stocks and separate entry errors, or raises fatal configuration error. | `MonitorStocks` should receive only the validated stock collection. Configuration errors are not per-stock quote/delivery failures. |
| `lib/infrastructure/market_data/market_data_errors.rb` | `MarketDataError` subclasses have normalized messages and selected safe metadata. | Catch this root for `quote failed`; use its safe message without raw HTTP body. |
| `lib/infrastructure/notifications/notification_errors.rb` | `NotificationError` subclasses have normalized messages and selected safe metadata. | Catch this root for `delivery failed`; do not infer that ambiguous delivery failed before send. |
| `spec/bin/bot_spec.rb` | Verifies config errors precede provider construction and that programming errors propagate. | Adapt to verify thin composition, ordered presentation, and no summary after unexpected error. |

The `.planning/codebase/ARCHITECTURE.md` and `INTEGRATIONS.md` maps predate Phases 2 and 3 in several details (for example, they mention older error types). Current source and tests are authoritative for implementation planning.

## Design Options and Recommendation

### Explicit results

- **Implicit `nil`/notifier return:** smallest immediate code change, but cannot distinguish alerted from suppressed without relying on unrelated notifier behavior. Reject.
- **Bare status symbols:** simple for the single-stock use case, but per-stock failures need ticker and safe reason and the run needs totals. Suitable only as the inner success signal.
- **Small value object for each stock outcome plus completed-run report:** clear public contract and easy to test. Prefer a simple Ruby `Struct` with keyword arguments (the repository already uses this in `StockConfig::Result`) or an equally small plain object. `Data.define` is available in Ruby 3.4, but adds no necessary benefit here; its immutable shell does not freeze mutable members automatically. Avoid a generic result framework. [Ruby `Data` reference](https://docs.ruby-lang.org/en/3.4/Data.html).

The outcome contract should admit exactly five statuses: below target, alerted, already alerted, quote failed, delivery failed. A failure result may carry a normalized reason; success results do not need raw provider data. The report should expose ordered results and totals. Define `checked` explicitly as the number of valid stocks attempted/processed by the workflow (including a stock with a quote or delivery failure); configuration-rejected entries are outside this run. Ensure `checked == alerted + suppressed + below_target + failed` for completed runs.

### Known-error isolation

The natural boundary is one `CheckStockTarget#call(stock)` within the `MonitorStocks` loop. Rescue `MarketDataError` and `NotificationError` specifically; never use bare `rescue`, `rescue StandardError`, or a provider-specific class. Ruby's default bare rescue catches all `StandardError` subclasses, so it would also hide programming defects such as `NoMethodError` or `ArgumentError`. [Ruby exception syntax](https://docs.ruby-lang.org/en/3.4/syntax/exceptions_rdoc.html).

Do not add another retry in `MonitorStocks`: Phase 3 services already own bounded retry. Do not retry ambiguous Telegram delivery or classify a notification failure as a quote failure. The normalized error class—not parsed message text—determines the category; the normalized message is only presentation detail. The two base classes can technically be instantiated with arbitrary messages, so a safe-reason formatter should use known fixed-message subclasses and a generic fallback for a bare or unknown subclass; do not blindly display any caught `error.message`. Keep the rescue scope around the single-stock check only, so an exception from an outcome callback is never misclassified as a quote/delivery failure.

### Suppression before Phase 6

An injected decision can answer whether a reached target is already alerted. The default production decision for Phase 4 must be false and must not read logs or a file. Tests can inject a true answer to prove the `already alerted` path skips notification and appears in outcomes and totals. Check the market price and target first; otherwise a stale suppression answer could hide a below-target observation that Phase 6 needs for re-arm behavior. Keep the port minimal now; Phase 6 may extend or replace it when durable confirmation, re-arm, and atomic persistence are actually designed.

### Per-stock presentation versus final report

Returning only a report at the end prevents earlier results from being printed when an unexpected error propagates midway. Prefer an injected `on_outcome` callback (or equivalent yield) in `MonitorStocks`, invoked once after each attempted stock has a completed outcome. `bin/bot` supplies the presentation callback and prints a final summary only after `MonitorStocks#call` returns normally. This keeps iteration in the workflow, console output at the executable boundary, and partial result lines visible on abort. No partial final summary or `ensure`-based summary.

## Pitfalls to Prevent

1. **Fake suppression:** Do not emit `already alerted` in normal Phase 4 execution without a real suppression signal. Phase 6 owns persistence.
2. **Hidden programming errors:** A broad rescue converts defects into ordinary failures and may wrongly continue the watchlist. Rescue the two known roots only.
3. **Unsafe diagnostics:** Never include exception `inspect`, raw HTTP response, provider URL, credentials, or environment contents. Use only normalized messages and validated ticker.
4. **Misleading summary:** Do not print a final report from `ensure` or after a raised unexpected error; it would imply completion.
5. **Overcounting:** Configuration-rejected entries are not valid stocks passed to `MonitorStocks`; define summary arithmetic over attempted valid stocks and assert it.
6. **Duplicate retries:** `MonitorStocks` must not retry calls already handled by `MarketDataService` or `NotificationService`.
7. **Premature Phase 6 design:** Do not add a persistence format, re-arm state machine, or log-reading suppression in Phase 4.

## Validation Architecture

All tests remain offline using injected fakes/doubles; no real BRAPI or Telegram calls. The project requires incremental RED, GREEN, REFACTOR checkpoints even though the GSD configuration currently reports `tdd_mode: false`.

| Requirement | Automated evidence to plan |
|-------------|---------------------------|
| MON-01 | `MonitorStocks` spec verifies every validated stock is attempted once in input order. |
| MON-02 | Quote and delivery error examples verify failure outcome for one stock and processing of later stocks. |
| MON-03 | Unexpected `RuntimeError`/programming-error example verifies propagation and no later checks; executable spec verifies no final summary. |
| MON-04 | Single-stock and monitor specs cover all five statuses; an injected true suppression decision skips notification. |
| MON-05 | Mixed-status run spec verifies exact totals and arithmetic, including both failure categories; empty/invalid config handling remains at config boundary. |
| MON-06 | `bin/bot` spec verifies `MonitorStocks` is composed/invoked once, and `bin/bot` does not iterate the stock collection. |

Suggested verification commands: targeted `bundle exec rspec spec/use_cases/check_stock_target_spec.rb`, new `spec/use_cases/monitor_stocks_spec.rb`, `spec/bin/bot_spec.rb`, then full `bundle exec rspec`. Report any manual test needed before a PR; a mocked offline end-to-end CLI test may make a live provider test unnecessary for this phase.

## Open Questions for Planning

- Choose the smallest success status API between symbols and a single-stock result object, preserving a public five-status result contract at `MonitorStocks`.
- Decide whether a suppression decision belongs as an optional dependency of `CheckStockTarget` or a small collaborator of `MonitorStocks`. It must be evaluated only after a reached target and must not introduce persistence or a second quote lookup.
- Determine safe CLI wording and whether to retain a progress line alongside each outcome; every attempted stock still needs exactly one explicit outcome line.

## Sources

### Primary
- Current repository code and specs listed above; baseline suite run on 2026-12-28.
- [Ruby 3.4 exception handling](https://docs.ruby-lang.org/en/3.4/syntax/exceptions_rdoc.html) — specific rescue behavior and propagation.
- [Ruby 3.4 `Data` reference](https://docs.ruby-lang.org/en/3.4/Data.html) — value-object option and shallow immutability caveat.
- [RSpec documentation](https://rspec.info/documentation/) — official test-double and expectation facilities already in the bundle.

## Metadata

- Research type: project-local design study with official Ruby/RSpec references.
- Confidence: high for current repository contracts and Ruby semantics; implementation choices remain planner decisions bounded by `04-CONTEXT.md`.
