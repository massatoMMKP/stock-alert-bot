# Roadmap: Stock Alert Bot

## Overview

This milestone evolves the existing one-shot Ruby bot into a reliable unattended stock-alert workflow through seven dependency-ordered technical phases. Work starts with the behavior-preserving `BrapiProvider` spec cleanup, then establishes precise target semantics, provider-independent integration failures, multi-stock orchestration, an operational contract, durable alert idempotency, and finally quota-aware external scheduling. GSD artifacts under `.planning/` replace Linear as the planning source of truth. Every phase is executed incrementally with tests, and no commit or external delivery action occurs without explicit user approval.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions, marked `INSERTED`

- [x] **Phase 1: BRAPI Spec Baseline** - Remove duplicated HTTP setup from the provider specs without changing production behavior. (completed 2026-12-18)
- [x] **Phase 2: Target Semantics and Input Validation** - Make percentage and absolute targets precise, exclusive, validated, and deterministic. (completed 2026-12-20)
- [x] **Phase 3: Stable Integration Errors and Transport Policy** - Hide provider-specific failures behind stable contracts with bounded HTTP behavior. (completed 2026-12-28)
- [x] **Phase 4: Multi-Stock Orchestration** - Run every configured stock sequentially with explicit outcomes and narrow failure isolation. (completed 2026-12-28)
- [ ] **Phase 5: Operational Contract and Repository Foundations** - Make runs observable, automatable, reproducible, and safe to contribute to.
- [ ] **Phase 6: Durable Alert Idempotency** - Suppress repeated alerts across restarts and re-arm only after a below-target observation.
- [ ] **Phase 7: Quota-Aware Periodic Operation** - Run the bounded one-shot command from an external scheduler without overlapping executions.

## Phase Details

### Phase 1: BRAPI Spec Baseline
**Goal**: Maintainers have a clearer `BrapiProvider` specification baseline with all existing behavior preserved.
**Depends on**: Nothing (first phase)
**Requirements**: TEST-01, TEST-02, TEST-03
**Success Criteria** (what must be TRUE):
  1. Maintainer can read the provider specs without repeated default HTTP response setup in each error context.
  2. The specs still prove the requested URL, optional Authorization header, HTTP failure, and missing-stock behavior.
  3. The complete automated suite passes without any production-code change or live external request.
**Plans**: 1/1 complete

### Phase 2: Target Semantics and Input Validation
**Goal**: Users can configure one unambiguous, precisely evaluated target per stock and receive useful errors before external calls.
**Depends on**: Phase 1
**Requirements**: TARG-01, TARG-02, TARG-03, TARG-04, TARG-05
**Success Criteria** (what must be TRUE):
  1. User can configure either a percentage target or an absolute-price target for each stock in YAML and both paths work through the live use case.
  2. User receives a contextual startup error when configuration is malformed, a ticker is missing, invalid, or duplicated, numeric values are invalid, or a stock defines both target types or neither.
  3. Invalid configuration is rejected before any BRAPI or Telegram request is attempted.
  4. A price exactly equal to the normalized threshold is treated as reached, using a documented decimal and rounding policy with deterministic boundary results.
**Plans**: 3 plans
  - Wave 1: `02-01-PLAN.md` — exclusive BigDecimal target semantics and exact boundary behavior
  - Wave 2 *(blocked on Wave 1)*: `02-02-PLAN.md` — safe YAML validation, normalization, duplicates, and contextual errors
  - Wave 3 *(blocked on Wave 2)*: `02-03-PLAN.md` — live use-case and executable side-effect barrier

### Phase 3: Stable Integration Errors and Transport Policy
**Goal**: Application workflows observe stable provider-independent failures while external calls remain finite and safe to retry.
**Depends on**: Phase 2
**Requirements**: INTG-01, INTG-02, INTG-03, INTG-04, INTG-05
**Success Criteria** (what must be TRUE):
  1. Application code receives the same shared market-data error contract for transport, timeout, HTTP, invalid-response, and unknown-ticker failures regardless of the concrete quote provider.
  2. Operator receives stable Telegram delivery failures for rejected, malformed, HTTP, timeout, and transport outcomes without credentials appearing in errors or diagnostics.
  3. BRAPI and Telegram connections and responses have finite configured timeout limits.
  4. Quote retries are capped and restricted to explicitly safe transient failures, while ambiguous Telegram delivery failures are not automatically retried.
**Plans**: 3 plans
  - Wave 1: `03-01-PLAN.md` — finite shared HTTP transport and stable integration error contracts
  - Wave 2 *(blocked on Wave 1)*: `03-02-PLAN.md` — complete BRAPI translation and bounded quote retry
  - Wave 2 *(blocked on Wave 1)*: `03-03-PLAN.md` — complete Telegram translation and duplicate-safe notification retry

### Phase 4: Multi-Stock Orchestration
**Goal**: Operators can run one testable workflow that checks the full watchlist and reports each result without hiding programming defects.
**Depends on**: Phase 3
**Requirements**: MON-01, MON-02, MON-03, MON-04, MON-05, MON-06
**Success Criteria** (what must be TRUE):
  1. User can invoke one sequential `MonitorStocks` workflow that attempts every configured stock in order.
  2. A known quote or delivery failure for one stock produces an explicit outcome and does not prevent later stocks from being checked.
  3. Operator receives one outcome per stock and a final summary totaling checked, alerted, suppressed, below-target, and failed stocks.
  4. Unexpected programming errors remain visible and stop the run instead of being converted into routine operational outcomes.
  5. `bin/bot` only composes dependencies, invokes the workflow, and handles process-level presentation.
**Plans**: TBD

### Phase 5: Operational Contract and Repository Foundations
**Goal**: Contributors and automation can run, diagnose, verify, and release the bot safely and reproducibly.
**Depends on**: Phase 4
**Requirements**: OPS-01, OPS-02, OPS-03, OPS-04, OPS-05, OPS-06
**Success Criteria** (what must be TRUE):
  1. Operator can distinguish successful, partially failed, and startup/configuration-failed runs through timestamped credential-safe events and documented exit semantics.
  2. Contributor can install dependencies, configure fictitious environment values, run tests, and execute the bot by following the tracked README with a pinned supported Ruby version.
  3. Local, generated, and secret-bearing files are protected by a tracked ignore policy, and operational output never includes raw authenticated requests or environment contents.
  4. Pull requests automatically run the complete offline RSpec suite and approved dependency/security checks.
  5. Contributor can find the architecture, license, release checks, and operational limitations in repository documentation.
**Plans**: 3 plans
  - Wave 1: `05-01-PLAN.md` — safe JSON events and process exit contract
  - Wave 2 *(blocked on Wave 1)*: `05-02-PLAN.md` — pinned Ruby, CI, security and architecture checks
  - Wave 3 *(blocked on Wave 2)*: `05-03-PLAN.md` — contributor and operational documentation

### Phase 6: Durable Alert Idempotency
**Goal**: Users receive one confirmed alert per active ticker-and-target condition across process restarts, with explicit re-arm behavior.
**Depends on**: Phase 5
**Requirements**: ALRT-01, ALRT-02, ALRT-03, ALRT-04, ALRT-05, ALRT-06, ALRT-07
**Success Criteria** (what must be TRUE):
  1. After a confirmed Telegram delivery, subsequent runs above the same normalized ticker-and-target threshold suppress the duplicate alert, including after process restart.
  2. A stock is eligible for a new alert only after a later valid observation below its target and a subsequent reached observation; changing the normalized target creates a distinct alert identity.
  3. Failed or ambiguous notification delivery does not mark the alert as sent and remains eligible for a later attempt.
  4. Alert state is stored through an injected boundary in a versioned local file, updated atomically, and protected from concurrent writers.
  5. Corrupt state and persistence failures are reported visibly, and automated tests cover crossing, repetition, restart, re-arm, target changes, and delivery failures.
**Plans**: TBD

### Phase 7: Quota-Aware Periodic Operation
**Goal**: Operators can run the reliable one-shot bot periodically on a chosen host without overlap, unbounded runtime, or accidental provider overuse.
**Depends on**: Phase 6
**Requirements**: SCHD-01, SCHD-02, SCHD-03, SCHD-04, SCHD-05
**Success Criteria** (what must be TRUE):
  1. Operator can launch the deterministic one-shot command from the selected external host scheduler without introducing an internal infinite loop.
  2. A second invocation exits promptly with an observable overlap outcome while another run owns the process lock.
  3. Operator can choose and document an interval that accounts for watchlist size, the active BRAPI plan, provider freshness, and request quota.
  4. Operator can calculate a bounded worst-case run duration from configured timeout and retry limits.
  5. Operator can verify scheduler configuration, restart/recovery behavior, and credential handling on the selected host.
**Plans**: TBD

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4 → 5 → 6 → 7.

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. BRAPI Spec Baseline | 1/1 | Complete | 2026-12-18 |
| 2. Target Semantics and Input Validation | 3/3 | Complete   | 2026-12-20 |
| 3. Stable Integration Errors and Transport Policy | 3/3 | Complete   | 2026-12-28 |
| 4. Multi-Stock Orchestration | 3/3 | Complete   | 2026-12-28 |
| 5. Operational Contract and Repository Foundations | 3/3 | Local verification complete; GitHub checks pending | - |
| 6. Durable Alert Idempotency | 0/TBD | Not started | - |
| 7. Quota-Aware Periodic Operation | 0/TBD | Not started | - |
