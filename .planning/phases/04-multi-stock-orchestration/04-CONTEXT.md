# Phase 4: Multi-Stock Orchestration - Context

**Gathered:** 2026-12-28
**Status:** Ready for planning

<domain>
## Phase Boundary

Move the sequential watchlist run into a testable `MonitorStocks` workflow. Report one explicit outcome for each attempted valid stock and a final run summary. Isolate known quote and delivery failures per stock, while unexpected programming errors remain visible and stop the run. Keep `bin/bot` responsible only for composition, invocation, and process-level presentation. Durable alert state, operational logging, and exit semantics belong to later phases.

</domain>

<decisions>
## Implementation Decisions

### Already-Alerted Outcome Before Durable State
- **D-01:** Do not infer prior alert delivery from logs. A log describes events; it is not the source of truth for suppression.
- **D-02:** Phase 4 must represent and test an `already alerted`/suppressed outcome through an injected decision boundary, but must not claim real cross-run suppression in the default runtime. Phase 6 supplies durable state and activates that behavior across runs.
- **D-03:** Never emit a suppressed outcome merely to fill a category. With no durable suppression state configured, a reached target is eligible for the normal notification attempt.

### Operational Failure Presentation
- **D-04:** Show the ticker, failure category (quote or delivery), and a safe, actionable reason from the normalized error contract. Do not expose raw provider bodies, credential-bearing URLs, tokens, chat IDs, headers, or environment contents.
- **D-05:** CLI outcome and diagnostic text remains in English, consistent with prior decisions; the existing Telegram message body is not part of this phase. Phase 4 presents per-stock outcomes and totals; timestamped operational logging is Phase 5 work.

### Unexpected Programming Errors
- **D-06:** Unexpected errors stop the run and retain their exception and stack trace; do not convert them into a routine stock failure or continue to later stocks.
- **D-07:** Results already presented for earlier stocks remain visible, but do not print a final summary after an unexpected error. A final summary must mean the watchlist run completed.

### Carried Forward
- **D-08:** Known failures are limited to the provider-independent market-data and notification error hierarchies established in Phase 3. No broad rescue.
- **D-09:** Load and validate the watchlist before provider calls. Valid entries retain order; configuration errors are reported separately, as established in Phase 2.

### The Agent's Discretion
- The precise result object names and how the injectable suppression decision is represented, provided the behavior above and clean dependency direction hold.
- Safe English wording of outcomes and summaries, and whether checked totals count attempted valid stocks or completed checks, provided the definition is explicit and consistently tested.

</decisions>

<canonical_refs>
## Canonical References

**Downstream work must read these before planning or implementing.** No external specification was introduced in this discussion.

### Scope and Prior Decisions
- `.planning/ROADMAP.md` — Phase 4 goal, boundaries, and success criteria; Phases 5 and 6 own logging and durable idempotency.
- `.planning/REQUIREMENTS.md` — MON-01 through MON-06 and later-phase boundaries.
- `.planning/PROJECT.md` — architecture, TDD, security, and approval constraints.
- `.planning/phases/02-target-semantics-and-input-validation/02-CONTEXT.md` — validation order and expected versus unexpected error presentation.
- `.planning/phases/03-stable-integration-errors-and-transport-policy/03-CONTEXT.md` — normalized integration errors, safe diagnostics, and retry policy.

### Existing Architecture
- `.planning/codebase/ARCHITECTURE.md` — composition root and use-case boundaries (may predate Phases 2 and 3; verify against current code).
- `.planning/codebase/INTEGRATIONS.md` — provider boundaries and credential locations (may predate Phase 3; verify against current code).
- `.planning/codebase/STACK.md` — Ruby and test stack.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `lib/use_cases/check_stock_target.rb`: injected single-stock price lookup, target evaluation, and notification; currently returns `nil` below target and a notifier return value after an alert.
- `lib/infrastructure/market_data/market_data_errors.rb` and `lib/infrastructure/notifications/notification_errors.rb`: normalized, credential-safe error families available for narrow failure isolation.
- `lib/infrastructure/stock_config.rb`: returns validated stocks and contextual entry errors before provider calls.

### Established Patterns
- Plain Ruby objects with constructor injection and no application framework.
- Provider specs are offline; behavior changes need incremental RED/GREEN/REFACTOR checkpoints and a full passing suite.
- `bin/bot` currently owns the sequential loop and prints only a progress line; Phase 4 moves orchestration to `MonitorStocks`.

### Integration Points
- `MonitorStocks` will invoke `CheckStockTarget` for each valid stock in order and expose per-stock outcomes plus a completed-run summary to `bin/bot`.
- Phase 6 will connect durable suppression state to the decision boundary introduced here, without treating logs as alert state.

</code_context>

<specifics>
## Specific Ideas

- An acceptable diagnostic shape is `PETR4: quote failed — market data request timed out`, using only normalized safe text.
- An unexpected error should leave earlier outcome lines visible but no completed-run summary.

</specifics>

<deferred>
## Deferred Ideas

- Phase 5: timestamped, credential-safe operational logging and process exit semantics.
- Phase 6: durable alert state, actual cross-run suppression, and re-arm behavior.

</deferred>

---

*Phase: 04-multi-stock-orchestration*
*Context gathered: 2026-12-28*
