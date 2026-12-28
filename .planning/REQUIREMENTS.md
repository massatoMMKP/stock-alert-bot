# Requirements: Stock Alert Bot

**Defined:** 2026-12-17
**Core Value:** Reliably notify the user when a configured asset target is reached, without coupling business rules to external providers.

## v1 Requirements

Requirements for the first GSD milestone: a reliable, unattended, periodically executed stock-alert workflow.

### Test Baseline

- [x] **TEST-01**: Maintainer can read the `BrapiProvider` specs without duplicated default HTTP response setup.
- [x] **TEST-02**: The refactored specs continue to verify the requested URL, optional Authorization header, HTTP failures, and missing-stock behavior without changing production code.
- [x] **TEST-03**: The complete automated test suite passes after the behavior-preserving spec refactor.

### Targets and Configuration

- [x] **TARG-01**: User can configure either a percentage target or an absolute-price target for each stock in YAML.
- [x] **TARG-02**: User receives a clear configuration error when a stock defines both target types or neither target type.
- [x] **TARG-03**: User receives contextual validation errors for malformed YAML, missing or invalid tickers, duplicate tickers, non-positive purchase prices, and invalid target values before any external request is made.
- [x] **TARG-04**: User receives an alert when the observed price is exactly equal to or greater than the configured threshold.
- [x] **TARG-05**: User gets deterministic target comparisons using a documented decimal representation and rounding policy rather than binary floating-point assumptions.

### Integration Resilience

- [x] **INTG-01**: Every market-data provider translates transport failures, timeouts, HTTP failures, invalid responses, and unknown tickers into a shared provider-independent error contract, so changing providers does not require changes to application use cases.
- [x] **INTG-02**: Operator receives stable notification errors for Telegram HTTP failures, rejected messages, invalid responses, and transport failures without exposing credentials.
- [x] **INTG-03**: External HTTP calls use finite, explicitly configured connection and response timeouts.
- [x] **INTG-04**: Transient quote retries, when enabled, are capped and limited to explicitly safe failures without layered or indefinite retry behavior.
- [x] **INTG-05**: Ambiguous Telegram delivery failures are not automatically retried in a way that can silently duplicate messages.

### Multi-Stock Monitoring

- [x] **MON-01**: User can run one testable `MonitorStocks` workflow that checks every configured stock sequentially.
- [x] **MON-02**: A known operational failure for one stock does not prevent later stocks from being checked.
- [x] **MON-03**: Unexpected programming errors remain visible and stop the run instead of being swallowed by broad exception handling.
- [x] **MON-04**: Operator receives one explicit outcome per stock, including below target, alerted, already alerted, quote failed, and delivery failed.
- [x] **MON-05**: Operator receives a run summary with totals for checked, alerted, suppressed, below-target, and failed stocks.
- [x] **MON-06**: `bin/bot` remains a thin composition root and delegates collection orchestration to `MonitorStocks`.

### Operations and Delivery

- [ ] **OPS-01**: Operator receives timestamped, credential-safe events that identify stock outcomes without logging raw authenticated URLs, headers, bodies, or environment contents.
- [ ] **OPS-02**: Automation can distinguish successful, partially failed, and startup/configuration-failed runs through documented process exit semantics.
- [ ] **OPS-03**: Contributor can install dependencies, configure fictitious environment values, run tests, and execute the bot by following the tracked README.
- [ ] **OPS-04**: Contributor uses a documented and pinned supported Ruby version, while generated, local, and secret-bearing files are protected by a tracked ignore policy.
- [ ] **OPS-05**: Pull requests automatically run the RSpec suite and approved dependency/security checks without making live BRAPI or Telegram calls.
- [ ] **OPS-06**: The repository documents its architecture, open-source license, release checks, and operational limitations.

### Alert Idempotency

- [ ] **ALRT-01**: The system identifies an alert using the ticker and normalized target definition rather than the ticker alone.
- [ ] **ALRT-02**: A confirmed Telegram delivery is persisted so subsequent process runs suppress the same still-active alert.
- [ ] **ALRT-03**: Suppression survives application restarts through a versioned local state file behind an injected storage boundary.
- [ ] **ALRT-04**: An alert is re-armed only after a later valid observation falls below its configured threshold.
- [ ] **ALRT-05**: A failed or unconfirmed notification remains eligible for a later delivery attempt because state is written only after confirmed delivery.
- [ ] **ALRT-06**: Alert state updates are atomic, concurrent writers are prevented, and corruption or write failures are reported rather than silently treated as empty state.
- [ ] **ALRT-07**: Automated tests verify first crossing, repeated above-target runs, restart suppression, below-target re-arm, target changes, and delivery failures.

### Periodic Execution

- [ ] **SCHD-01**: Operator can execute the bot as a deterministic one-shot command from an external scheduler rather than an internal infinite loop.
- [ ] **SCHD-02**: Overlapping scheduled runs are prevented through a non-blocking process lock with an observable outcome.
- [ ] **SCHD-03**: Operator can choose and document an execution interval based on the configured watchlist, active BRAPI plan, provider freshness, and request quota.
- [ ] **SCHD-04**: Scheduled execution has a bounded worst-case duration derived from finite request timeouts and retry limits.
- [ ] **SCHD-05**: Operator can verify the selected host scheduler configuration and recovery behavior without exposing credentials.

## v2 Requirements

Deferred until real operation demonstrates the need.

### Provider Efficiency

- **PROV-01**: Operator can use BRAPI batching when the active plan and watchlist size justify a changed provider contract.
- **PROV-02**: Operator can enable bounded concurrency when measured sequential runtime is a problem and the active provider plan permits it.
- **PROV-03**: User can select an alternate market-data or notification provider after a concrete integration requirement exists.

### Operational Tools

- **TOOL-01**: Operator can inspect and intentionally reset alert state through a dedicated command.
- **TOOL-02**: Operator receives an automated quota forecast when manual interval calculation becomes insufficient.
- **TOOL-03**: Operator can configure re-arm hysteresis if real price oscillation causes excessive repeat crossings.
- **TOOL-04**: Operator can migrate alert state to a database when multi-process, multi-user, or remote-deployment requirements make a local file insufficient.

## Out of Scope

Explicit exclusions for this milestone and product direction.

| Feature | Reason |
|---------|--------|
| Automatic trading or brokerage integration | The product only monitors and notifies; it must never move money or execute trades. |
| Rails or another application framework | Plain Ruby is an explicit simplicity and learning constraint. |
| High-frequency or real-time polling | Provider freshness and quotas do not justify it, and the bot is not a trading engine. |
| Notification on every above-target poll | It conflicts with the selected persisted crossing/re-arm policy. |
| Internal long-running daemon | External scheduling preserves a simpler deterministic one-shot process. |
| Infinite retries or unbounded concurrency | These can exhaust quotas, delay the watchlist, and amplify incidents. |
| Exactly-once Telegram delivery guarantee | Network ambiguity prevents proving exactly-once behavior without end-to-end provider idempotency. |
| Technical indicators, charts, portfolio accounting, or recommendations | They expand scope beyond reliable threshold monitoring. |

## Definition of Done

- Every v1 requirement is mapped to exactly one roadmap phase.
- Each behavioral change follows an observable RED-GREEN-REFACTOR cycle where applicable.
- The complete RSpec suite passes with no live external API calls.
- Required manual operational checks are recorded in verification artifacts.
- No credentials or sensitive request data appear in code, fixtures, logs, planning files, commits, or CI output.
- Each phase receives explicit approval before its Git commit or external delivery action.

## Traceability

Every v1 requirement is mapped to exactly one roadmap phase.

| Requirement | Phase | Status |
|-------------|-------|--------|
| TEST-01 | Phase 1 | Complete |
| TEST-02 | Phase 1 | Complete |
| TEST-03 | Phase 1 | Complete |
| TARG-01 | Phase 2 | Complete |
| TARG-02 | Phase 2 | Complete |
| TARG-03 | Phase 2 | Complete |
| TARG-04 | Phase 2 | Complete |
| TARG-05 | Phase 2 | Complete |
| INTG-01 | Phase 3 | Complete |
| INTG-02 | Phase 3 | Complete |
| INTG-03 | Phase 3 | Complete |
| INTG-04 | Phase 3 | Complete |
| INTG-05 | Phase 3 | Complete |
| MON-01 | Phase 4 | Complete |
| MON-02 | Phase 4 | Complete |
| MON-03 | Phase 4 | Complete |
| MON-04 | Phase 4 | Complete |
| MON-05 | Phase 4 | Complete |
| MON-06 | Phase 4 | Complete |
| OPS-01 | Phase 5 | Pending |
| OPS-02 | Phase 5 | Pending |
| OPS-03 | Phase 5 | Pending |
| OPS-04 | Phase 5 | Pending |
| OPS-05 | Phase 5 | Pending |
| OPS-06 | Phase 5 | Pending |
| ALRT-01 | Phase 6 | Pending |
| ALRT-02 | Phase 6 | Pending |
| ALRT-03 | Phase 6 | Pending |
| ALRT-04 | Phase 6 | Pending |
| ALRT-05 | Phase 6 | Pending |
| ALRT-06 | Phase 6 | Pending |
| ALRT-07 | Phase 6 | Pending |
| SCHD-01 | Phase 7 | Pending |
| SCHD-02 | Phase 7 | Pending |
| SCHD-03 | Phase 7 | Pending |
| SCHD-04 | Phase 7 | Pending |
| SCHD-05 | Phase 7 | Pending |

**Coverage:**
- v1 requirements: 37 total
- Mapped to phases: 37
- Unmapped: 0 ✓

---
*Requirements defined: 2026-12-17*
*Last updated: 2026-12-17 after roadmap creation*
