# Feature Research

**Domain:** Personal, open-source financial price alert bot (monitoring and notification only)
**Researched:** 2026-12-17
**Confidence:** HIGH for the repository-specific recommendations; MEDIUM for ecosystem expectations because the product intentionally targets a narrow personal-use scope

## Feature Landscape

### Table Stakes (Users Expect These)

Features below are the minimum for a price alert bot that can run unattended without becoming noisy or misleading.

| Feature | Why Expected | Complexity | Notes |
|---------|--------------|------------|-------|
| Multi-stock monitoring in one run | A watchlist bot must check every configured asset, not just the first successful one | MEDIUM | Extract a `MonitorStocks` application use case; keep `bin/bot` as composition only. Return one outcome per ticker so the full run is testable. |
| Per-stock failure isolation | One missing quote or provider failure must not prevent later assets from being evaluated | MEDIUM | Rescue only known operational errors at the orchestration boundary, record the failed ticker, continue, and summarize partial failure. Invalid global configuration should still fail before monitoring starts. |
| Explicit target semantics | Users must know exactly what “target reached” means | MEDIUM | Support percentage-from-purchase-price and absolute-price thresholds. For the first complete version, require exactly one target type per stock; treating both as invalid is clearer than an implicit OR/AND rule. Use upward `current_price >= threshold` semantics and document equality. |
| Validated configuration and domain inputs | A typo must fail with actionable context before any remote request or alert is sent | MEDIUM | Validate YAML shape, unique tickers, accepted ticker syntax, positive numeric prices, one target, and required credentials. Errors should identify the file and stock entry without exposing credentials. |
| Provider-independent market-data failures | Operators need stable failure categories rather than raw `Net::HTTP`, JSON, or key errors | MEDIUM | Normalize transport/timeout, HTTP status, unavailable ticker, malformed JSON, and invalid schema into application-facing errors while preserving a safe cause for logs/tests. |
| Confirmed notification delivery | The bot must distinguish an evaluated target from a successfully delivered alert | LOW | Telegram `sendMessage` returns the sent message on success; update alert state only after the provider reports success. A failure remains eligible for retry on the next run. |
| Duplicate-alert prevention across runs | Periodic checks otherwise resend the same alert every time the price remains above the threshold | HIGH | Persist alert state keyed by ticker plus normalized target definition. Alert once when becoming active, suppress while still active, and re-arm only after a later observation below the threshold. Use an atomic local file before considering a database. |
| Periodic, quota-aware execution | A monitoring bot must run repeatedly at a useful cadence without exhausting provider allowance | MEDIUM | Keep the application as a deterministic one-shot command and schedule it externally (cron/launchd/systemd timer). Document an interval that respects BRAPI plan delay and monthly quota; do not poll faster than source data changes. Prevent overlapping runs. |
| Safe operational visibility | An unattended user needs to know what was checked, alerted, suppressed, or failed | MEDIUM | Emit concise timestamped, credential-redacted events plus a run summary: checked, alerted, suppressed, below target, and failed. Use stable process exit semantics for success, partial failure, and startup/config failure. |
| Automated behavioral verification | Alerting, persistence, and recovery changes are too stateful to validate manually | MEDIUM | Continue RSpec TDD with injected clock/state store/provider doubles. Cover exact threshold equality, repeated runs, re-arm, restart, delivery failure, malformed configuration, and one-failure-does-not-stop-the-rest. |

### Differentiators (Competitive Advantage)

This bot should differentiate on transparency and maintainability, not on breadth of trading features.

| Feature | Value Proposition | Complexity | Notes |
|---------|-------------------|------------|-------|
| Explainable per-stock outcomes | The user can understand why an alert did or did not fire without reading implementation code | MEDIUM | Model outcomes such as `below_target`, `alerted`, `already_alerted`, `quote_failed`, and `delivery_failed`; expose target type/value and observed price, never credentials. |
| Inspectable local-first state | Duplicate suppression remains understandable, portable, and operable without a hosted database | MEDIUM | Store a small versioned JSON/YAML state file through an injected repository interface; write atomically and document how deletion resets alert history. |
| Provider-independent core rules | BRAPI or Telegram can evolve without changing target decisions | MEDIUM | Preserve the existing ports/adapters direction. Keep target evaluation, event identity, and re-arm rules in domain/application code, with provider-specific parsing at adapter edges. |
| Educational TDD workflow | Every behavior is introduced through a small, reviewable RED-GREEN-REFACTOR slice | LOW | Treat tests and explicit acceptance examples as part of the feature contract. This is especially valuable for failure isolation and state transitions. |
| Quota forecast from configuration | A user can choose a safe schedule before deployment | LOW | Document or calculate estimated monthly requests as `runs per month × tickers per run`, adjusted only if a paid plan later enables batching. Warn when configured cadence exceeds an explicit budget. |

### Anti-Features (Commonly Requested, Often Problematic)

| Feature | Why Requested | Why Problematic | Alternative |
|---------|---------------|-----------------|-------------|
| Automatic trading or brokerage integration | Turns an alert directly into an action | Material financial and security risk, regulatory complexity, and contradicts the product boundary | Send informative Telegram alerts only; the user makes every trading decision independently |
| “Real-time” or high-frequency polling | Sounds more timely | BRAPI data itself is delayed by plan, quotas are finite, and the project is not suitable for execution strategies | Choose a cadence no faster than provider freshness and quota permit |
| Notification on every poll above target | Appears to guarantee the alert is noticed | Creates alert fatigue and makes periodic execution unusable | Crossing-style, persisted notification state with explicit re-arm below the threshold |
| Unbounded parallel quote requests | Reduces apparent run time | BRAPI concurrency limits vary by plan and the free plan allows one concurrent request; parallelism also complicates deterministic learning/tests | Sequential processing now; add bounded, plan-aware concurrency only after measured need |
| Infinite retries | Tries to hide transient outages | Consumes quota, delays the remaining watchlist, and can amplify provider incidents | Finite timeouts; at most a small capped retry policy for explicitly transient failures, then record failure and continue |
| Long-running daemon as the first scheduler | Keeps scheduling “inside the app” | Adds lifecycle, signal, overlap, reload, and recovery complexity before core behavior is reliable | Preserve a one-shot command and use an operating-system scheduler with overlap prevention |
| Technical indicators, charts, portfolio accounting, or recommendations | Makes the bot resemble a full market platform | Large scope expansion unrelated to reliable threshold notification; may imply financial advice | Restrict the milestone to price/percentage targets, outcomes, and notification delivery |
| Multiple market-data or notification providers now | Suggests future flexibility | Creates speculative abstractions and doubles the integration/test surface without a concrete user need | Maintain small provider boundaries but implement only BRAPI and Telegram until a real requirement appears |
| Database in the initial stateful version | Feels production-grade | Adds deployment and migration overhead disproportionate to a personal bot | Atomic local state file behind an interface; migrate only if concurrency or multi-user needs demand it |
| Exactly-once delivery guarantee | Sounds stronger than duplicate suppression | A network failure after Telegram accepts a message but before the bot receives confirmation makes exact knowledge impossible without end-to-end idempotency support | Document best-effort at-least-once delivery and suppress repeats after confirmed success |

## Feature Dependencies

```text
[BrapiProvider spec refactor]
    └──supports──> [Provider error normalization]

[Validated configuration + target semantics]
    └──requires──> [Precise target comparison]
                         └──enables──> [Stable alert-event identity]
                                              └──requires──> [Persistent alert state]
                                                                   └──enables──> [Safe periodic execution]

[Multi-stock MonitorStocks use case]
    ├──requires──> [Per-stock outcome model]
    ├──requires──> [Provider error normalization]
    └──enables──> [Per-stock failure isolation]
                         └──feeds──> [Run summary and exit status]

[Confirmed Telegram delivery]
    └──required-before──> [Mark alert event as delivered]

[External scheduler + overlap prevention]
    ├──requires──> [One-shot deterministic run]
    ├──requires──> [Persistent alert state]
    └──requires──> [Quota-aware interval]

[Unbounded concurrency] ──conflicts──> [Free-plan concurrency limit + deterministic sequential orchestration]
[Every-poll notification] ──conflicts──> [Duplicate-alert prevention]
```

### Dependency Notes

- **The small `BrapiProvider` spec refactor supports error normalization:** removing duplicated setup first makes the next provider failure examples clearer without mixing production behavior into the refactor.
- **Target semantics require precise comparison:** event identity and re-arm behavior cannot be stable until numeric representation, equality, target type, and the “both targets configured” rule are explicit.
- **Duplicate prevention requires persistent alert state:** in-memory flags cannot survive the externally scheduled one-shot process model.
- **Periodic execution requires duplicate prevention:** scheduling the current level-triggered behavior would resend alerts continuously.
- **Persistent state must follow confirmed delivery:** writing “delivered” before Telegram confirms success can permanently lose an alert; writing it after confirmation yields honest best-effort at-least-once semantics.
- **Failure isolation requires normalized operational errors:** orchestration should continue for expected provider failures but must not broadly rescue programming defects.
- **Observability depends on explicit outcomes:** logs and exit status should summarize modeled results, not infer them from arbitrary exceptions or console strings.
- **Provider quota constrains cadence and concurrency:** BRAPI currently documents plan-specific monthly, simultaneous-request, batching, and data-delay limits; scheduler defaults must be derived from the actual plan.

## MVP Definition

Here “v1” means the next reliable unattended-monitoring milestone, building on the already working one-shot percentage alert path.

### Launch With (v1)

- [ ] `BrapiProvider` spec cleanup with unchanged behavior — establishes the agreed first, low-risk GSD work item.
- [ ] Testable multi-stock `MonitorStocks` orchestration — makes complete-run behavior executable outside `bin/bot`.
- [ ] Per-stock failure isolation with typed provider errors — one bad asset no longer hides all later results.
- [ ] Validated configuration and exactly one percentage or absolute target per stock — removes ambiguous and invalid runtime states.
- [ ] Exact threshold and money semantics — use a precise numeric policy and define equality as reached.
- [ ] Persistent crossing-style duplicate suppression — alert once, suppress while active, and re-arm below threshold across process restarts.
- [ ] Confirmed Telegram delivery before state transition — failed delivery remains retriable.
- [ ] Quota-aware external scheduling guidance and overlap prevention — enables periodic operation without daemon complexity.
- [ ] Credential-safe per-stock outcomes and run summary — makes unattended partial failures diagnosable.
- [ ] RSpec acceptance coverage for complete multi-run behavior — preserves the educational RED-GREEN-REFACTOR workflow.

### Add After Validation (v1.x)

- [ ] Capped transient retry with backoff and jitter — add after finite HTTP timeouts and error categories are proven in production-like runs.
- [ ] Quota consumption warning/forecast command — add when scheduling is configured or the watchlist grows enough that manual estimation is error-prone.
- [ ] Optional batching for eligible BRAPI plans — add only when the configured paid plan and watchlist size justify a changed provider contract.
- [ ] State inspection/reset command — add when hand-editing or deleting the local state file becomes an operational burden.
- [ ] Configurable re-arm hysteresis — add only if prices oscillating around the threshold cause repeated crossing alerts in practice.

### Future Consideration (v2+)

- [ ] Bounded concurrency — defer until sequential runtime is measured as a problem and the active BRAPI plan permits more than one simultaneous request.
- [ ] Alternate provider adapters — defer until BRAPI or Telegram no longer meets a concrete requirement.
- [ ] Database-backed alert state — defer until multi-process, multi-user, or remote deployment makes local atomic state insufficient.
- [ ] Downward targets or richer operators — defer until there is an explicit user story; model them as named operators rather than overloaded booleans.
- [ ] Hosted health checks or metrics backend — defer while local logs and run summaries adequately support a personal bot.

## Feature Prioritization Matrix

| Feature | User Value | Implementation Cost | Priority |
|---------|------------|---------------------|----------|
| `BrapiProvider` spec cleanup | LOW | LOW | P1 (agreed prerequisite) |
| Multi-stock orchestration | HIGH | MEDIUM | P1 |
| Per-stock failure isolation | HIGH | MEDIUM | P1 |
| Provider error normalization | HIGH | MEDIUM | P1 |
| Configuration/domain validation | HIGH | MEDIUM | P1 |
| Absolute vs percentage target semantics | HIGH | MEDIUM | P1 |
| Precise threshold comparison | HIGH | MEDIUM | P1 |
| Persistent duplicate suppression and re-arm | HIGH | HIGH | P1 |
| Confirmed delivery state transition | HIGH | MEDIUM | P1 |
| Periodic external scheduling and overlap prevention | HIGH | MEDIUM | P1 |
| Safe logs, run summary, and exit status | HIGH | MEDIUM | P1 |
| Capped transient retry | MEDIUM | MEDIUM | P2 |
| Quota forecast/warning | MEDIUM | LOW | P2 |
| State inspection/reset command | MEDIUM | LOW | P2 |
| Provider batching | MEDIUM | HIGH | P2, plan-dependent |
| Bounded concurrency | LOW | HIGH | P3 |
| Alternate providers | LOW | HIGH | P3 |
| Technical indicators/charts | LOW | HIGH | Excluded |
| Automatic trading | N/A | VERY HIGH | Excluded |

**Priority key:**
- P1: Must have for reliable unattended monitoring
- P2: Should have after real operation validates the need
- P3: Future consideration only after measured constraints
- Excluded: Conflicts with product scope

## Competitor Feature Analysis

The comparison is used only to clarify expected alert semantics. The project is not trying to match a commercial charting platform.

| Feature | TradingView price alerts | Typical one-shot script | Our Approach |
|---------|--------------------------|-------------------------|--------------|
| Threshold operators | Explicit crossing, crossing-up/down, greater-than, and less-than operators | Often an implicit `price >= target` check | Start with explicit upward threshold semantics; implement persisted crossing-style notification behavior and defer richer operators |
| Trigger frequency | Price alerts expose “only once” or “every time”; other alert types add interval-specific frequencies | Repeats whenever the scheduler reruns unless custom state exists | “Once while active,” persisted across restarts, then re-arm after a below-threshold observation |
| Multiple symbols | Commercial watchlist alerts process symbols independently | A loop commonly aborts on the first unhandled exception | A testable orchestration use case returns an independent outcome per ticker and continues after known operational failures |
| Scheduling | Hosted service runs alerts continuously | Cron or equivalent reruns a command | One-shot Ruby command plus external scheduler, quota-aware cadence, and overlap prevention |
| Delivery | Multiple hosted notification channels | Console/email/webhook varies | Telegram only, with confirmed response before local state is marked delivered |
| Scope | Price, indicators, drawings, strategies, charts | Usually narrow and custom | Price/percentage monitoring only; no recommendations or trading |

## Sources

- [BRAPI — API limits](https://brapi.dev/faq/quais-as-limitacoes) (official, HIGH confidence): plan-specific monthly quota, concurrent request, tickers-per-call, and quote-delay limits. As researched, the free plan lists 1,000 requests/month, one concurrent request, one ticker per call, and approximately 30-minute delayed stock data.
- [BRAPI — How requests are counted](https://brapi.dev/faq/como-a-api-e-calculada) (official, HIGH confidence): each completed HTTP call counts as one request; batching, when the plan supports it, can include multiple tickers in one call; polling should match required data recency.
- [BRAPI — Behavior at quota limits](https://brapi.dev/faq/tem-algum-limite) (official, HIGH confidence): clients should handle exhausted quota rather than retry indefinitely and should avoid polling faster than the provider's data delay.
- [TradingView — Configure alerts](https://www.tradingview.com/support/solutions/43000763312-learn-how-to-configure-alerts/) (official product documentation, MEDIUM confidence for ecosystem convention): distinguishes crossing/crossing-direction operators from greater-than/less-than and exposes trigger-frequency choices.
- [TradingView — Price alerts](https://www.tradingview.com/support/solutions/43000763313-how-to-use-price-alerts/) (official product documentation, MEDIUM confidence for ecosystem convention): confirms that price alerts center on a symbol, a threshold, and an explicit crossing or comparison operator.
- [Telegram Bot API — `sendMessage`](https://core.telegram.org/bots/api#sendmessage) (official, HIGH confidence): successful text delivery returns the sent `Message`, providing the adapter's success boundary.
- Repository evidence: `.planning/PROJECT.md`, `.planning/codebase/ARCHITECTURE.md`, and `.planning/codebase/CONCERNS.md` (HIGH confidence for current behavior and constraints).

---
*Feature research for: Stock Alert Bot*
*Researched: 2026-12-17*
