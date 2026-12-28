# Phase 3: Stable Integration Errors and Transport Policy - Context

**Gathered:** 2026-12-28
**Status:** Ready for planning

<domain>
## Phase Boundary

Define provider-independent market-data and notification failure contracts, configure finite BRAPI and Telegram transport timeouts, and add narrowly bounded retry behavior. This phase does not yet add multi-stock failure isolation, run summaries, process exit semantics, scheduling, batching, or alert persistence.

</domain>

<decisions>
## Implementation Decisions

### Provider-Independent Error Contracts
- **D-01:** Use one shared base error for market-data failures with a small set of provider-independent subclasses for transport, timeout, HTTP, invalid response, and unknown ticker.
- **D-02:** Use an equivalent notification error hierarchy for transport, timeout, HTTP, rejected response, and invalid response outcomes.
- **D-03:** HTTP error objects may carry the status code, but application policy must never depend on BRAPI- or Telegram-specific exception classes or parse exception-message text.
- **D-04:** Keep the hierarchy intentionally small: do not create a class per HTTP status or duplicate provider-specific taxonomies above the adapter boundary.

### BRAPI Plan and Quote Retries
- **D-05:** The bot uses the BRAPI Gratuito plan and is expected to remain on it. Planning must respect its current quota, one-request concurrency limit, one-ticker-per-call limit, and data freshness rather than assuming a paid-plan budget.
- **D-06:** A quote request may perform at most one retry, for a hard maximum of two attempts.
- **D-07:** Retry only safe transient quote failures: connection/transport failures, timeouts, HTTP 429, and HTTP 500, 502, 503, or 504.
- **D-08:** Never retry HTTP 400, 401, 403, or 404; unknown ticker; invalid JSON/schema; or other deterministic response failures.
- **D-09:** For BRAPI HTTP 429, honor a valid `Retry-After` only when it fits inside the configured bounded wait policy. A long or invalid delay fails immediately rather than sleeping indefinitely.
- **D-10:** Retry ownership must exist in one layer only. Do not layer retries in both the provider and service.

### Transport Timeouts
- **D-11:** Configure a 5-second connection timeout for both BRAPI and Telegram.
- **D-12:** Configure a 5-second write timeout where the Ruby HTTP transport supports it.
- **D-13:** Configure a 10-second response/read timeout for both providers.
- **D-14:** Timeout values must be explicit, finite, injectable/testable, and must not mutate global `Net::HTTP` state.
- **D-15:** The precise short backoff used for a non-429 quote retry is the planner's discretion, provided it is bounded, deterministic in tests, and preserves the one-retry maximum.

### Telegram Delivery Ambiguity
- **D-16:** Never automatically retry a Telegram timeout, connection interruption, unreadable response, or any result where delivery might have occurred.
- **D-17:** Do not retry a generic valid `ok: false` response by default; permanent rejection remains a stable notification failure.
- **D-18:** The only permitted Telegram retry is a valid structured rejection that proves the request was not delivered and supplies a usable `retry_after` value, such as explicit rate limiting.
- **D-19:** A Telegram retry is also capped at one retry and must be skipped when `retry_after` exceeds the bounded wait policy.
- **D-20:** Credential-bearing URLs, tokens, chat IDs, headers, raw provider bodies, and environment contents must never appear in normalized errors or diagnostics.

### Carried Forward
- **D-21:** Runtime-facing messages remain in English; expected operational failures are clean and typed, while unexpected programming errors remain visible.
- **D-22:** Unit tests remain fully offline and inject transport/test doubles; no real BRAPI or Telegram request is part of phase verification.
- **D-23:** Domain and use-case code must not depend on BRAPI, Telegram, HTTP, JSON, or provider-specific exceptions.

### the agent's Discretion
- Exact module/class names and namespace layout for the two small error hierarchies.
- Whether retry policy sits in the existing service wrapper or a focused injected policy object, provided there is a single owner and no speculative abstraction.
- Exact credential-safe English wording for normalized errors.
- Exact bounded backoff below the approved attempt and timeout limits.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase Scope and Requirements
- `.planning/ROADMAP.md` § Phase 3 — phase goal, dependencies, and success criteria.
- `.planning/REQUIREMENTS.md` § Integration Resilience — INTG-01 through INTG-05 and milestone exclusions.
- `.planning/PROJECT.md` — core value, architectural constraints, approval policy, and current state.
- `.planning/phases/02-target-semantics-and-input-validation/02-CONTEXT.md` — carried-forward error presentation, dependency-boundary, and testing decisions.

### Existing Architecture
- `.planning/codebase/ARCHITECTURE.md` — provider/service boundaries, current error propagation, and composition root.
- `.planning/codebase/INTEGRATIONS.md` — BRAPI and Telegram endpoints, credentials, response contracts, and current failure behavior.
- `.planning/codebase/STACK.md` — Ruby, `Net::HTTP`, JSON, RSpec, and dependency constraints.

### Official Provider Documentation
- `https://brapi.dev/docs` — current BRAPI HTTP errors, `Retry-After`, and authentication behavior; re-check during research because provider policy can change.
- `https://brapi.dev/faq/quais-as-limitacoes` — current Gratuito-plan quota, concurrency, ticker-per-call, and freshness limits; re-check during research.
- `https://core.telegram.org/bots/api` — Telegram unsuccessful-response structure and `retry_after`; re-check during research.
- `https://docs.ruby-lang.org/en/master/Net/HTTP.html` — supported per-connection timeout controls for the active Ruby runtime.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `MarketDataError` and `StockNotFoundError` in `lib/infrastructure/market_data/market_data_errors.rb` provide the starting shared market-data boundary.
- `MarketDataService` is currently a pass-through wrapper and is a natural candidate for the single quote-retry policy owner.
- `NotificationService` already separates message formatting from `TelegramProvider` delivery.
- Both providers already accept an injected HTTP client, preserving offline testability.

### Established Patterns
- Concrete adapters translate HTTP/JSON details and raise typed exceptions; use cases depend only on behavioral collaborators.
- Ruby files use explicit `require_relative`, keyword dependency injection, two-space indentation, and focused RSpec doubles.
- External failures are tested without live requests; the complete suite must remain offline.

### Integration Points
- `BrapiProvider#price_for` currently uses `Net::HTTP.get_response`, handles only non-200 and empty results, and leaks parsing/schema/transport exceptions.
- `TelegramProvider#send_message` currently uses `Net::HTTP.post_form`, nests `APIError`, and lacks timeout, transport, and structured retry-after handling.
- `bin/bot` wires concrete providers and services; it may inject timeout/retry settings but must remain a thin composition root.
- `CheckStockTarget` must continue to observe provider-independent collaborators and must not acquire HTTP or provider branching.

</code_context>

<specifics>
## Specific Ideas

- Preferred error shape: a base error plus semantic subclasses, not one message-only exception and not a class for every HTTP code.
- BRAPI Gratuito is a deliberate long-term constraint for this project.
- Preferred timeout budget: 5 seconds to connect, 5 seconds to write, and 10 seconds to read a response.
- Duplicate Telegram delivery is considered worse than missing an automatic retry; ambiguous delivery is therefore never retried.

</specifics>

<deferred>
## Deferred Ideas

- Multi-stock continuation and per-stock outcome reporting remain in Phase 4.
- Process exit semantics, operational logging, CI, and delivery documentation remain in Phase 5.
- Batching and alternate providers remain v2 scope.
- Scheduling cadence and quota forecasting remain in Phase 7.

</deferred>

---

*Phase: 3-Stable Integration Errors and Transport Policy*
*Context gathered: 2026-12-28*
