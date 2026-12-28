# Phase 4: Implementation Patterns

**Mapped:** 2026-12-28

## Closest Existing Analogs

| New responsibility | Existing analog | Preserve | Change deliberately |
|--------------------|-----------------|----------|---------------------|
| `MonitorStocks` workflow | `CheckStockTarget#call` and the loop in `bin/bot` | Constructor injection, `#call`, order of configured stocks | Move iteration and per-stock known-error isolation out of `bin/bot`. |
| Per-stock and run results | `StockConfig::Result` and `StockConfig::EntryError` | Small keyword-init Ruby value objects with explicit fields | Define five outcome statuses and completed-run totals, not implicit `nil`/notifier returns. |
| Known-error isolation | `MarketDataError` and `NotificationError` roots | Provider-independent semantic classes | Rescue only these two roots per stock; no provider classes, generic rescue, or message parsing. |
| Presentation callback | `bin/bot` injected `output` and `warning` callables | Console output stays at executable boundary | Let the workflow publish each completed outcome without printing it itself. |
| Suppression decision | Existing injected `market_data` and `notifier` collaborators | No domain dependence on storage or Telegram | Add only the minimal injectable decision needed for a reached target; default to no suppression before Phase 6. |
| Offline tests | `spec/use_cases/check_stock_target_spec.rb` and `spec/bin/bot_spec.rb` | RSpec doubles, exact call/order assertions, fake credentials | Add `spec/use_cases/monitor_stocks_spec.rb` and all five result paths. |

## File Mapping

| Planned file | Closest source/spec | Notes |
|--------------|---------------------|-------|
| `lib/use_cases/check_stock_target.rb` | Existing same file | Make successful outcomes explicit; keep quote and notification errors propagated. |
| `spec/use_cases/check_stock_target_spec.rb` | Existing same file | RED tests for below-target, alerted, and injected already-alerted behavior. |
| `lib/use_cases/monitor_stocks.rb` | `CheckStockTarget` plus `bin/bot` loop | Own sequential iteration, narrow rescues, per-stock results, callback, and completed summary. |
| `spec/use_cases/monitor_stocks_spec.rb` | `spec/use_cases/check_stock_target_spec.rb` | Cover ordered collection, both operational failures, unexpected abort, all counts, safe reasons. |
| `bin/bot` | Existing same file | Retain loading/composition and process-level formatting; delegate collection iteration. |
| `spec/bin/bot_spec.rb` | Existing same file | Preserve configuration-before-credentials test; assert workflow invocation and output contract. |

## Conventions and Scope

- Use explicit `require_relative`, plain Ruby, keyword constructor injection, two-space indentation, and the existing RSpec suite.
- Keep `Stock` independent of adapters, logging, YAML, and process output.
- No real API calls, new gem, generic result framework, persisted state, log-based suppression, scheduler, or new exit-code policy.
- Record RED, GREEN, and REFACTOR checkpoints per increment; run the full suite before treating the phase as ready.
- No live manual test is presently required; reassess before a PR.
