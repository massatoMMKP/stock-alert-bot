# Project Research Summary

**Project:** Stock Alert Bot
**Domain:** Personal, open-source financial price-alert CLI and unattended scheduled job
**Researched:** 2026-12-17
**Confidence:** HIGH

## Executive Summary

Stock Alert Bot should evolve as a small layered Ruby application, not as a worker platform. The existing domain/use-case/infrastructure direction is sound: keep `bin/bot` as a thin composition root, add a synchronous `MonitorStocks` application workflow, preserve provider adapters at the edges, and keep target decisions free of YAML, HTTP, Telegram, files, logging, and scheduling. A one-shot process launched by an external scheduler is the simplest reliable production shape for a personal bot.

The next milestone should be delivered as small TDD slices in dependency order. Begin with the agreed behavior-preserving BRAPI spec cleanup, then define precise target/configuration semantics, establish stable integration errors, extract multi-stock orchestration, add safe operational outcomes, implement durable duplicate suppression, and only then enable periodic execution. Prefer Ruby 3.4, RSpec, standard-library components, sequential execution, and a local atomic state file; add `BigDecimal` because exact threshold behavior justifies it.

The main risks are ambiguous target rules, broad exception handling, unsafe retries, duplicate or lost Telegram alerts, corrupt state, overlapping runs, and credential leakage. Mitigate them with full-input validation, narrow provider-independent error types, separate retry policies for quote reads and notification writes, confirmed-delivery-before-state persistence, atomic file replacement plus locking, allowlisted structured logs, and explicit RED-GREEN-REFACTOR checkpoints. Do not schedule the current stateless behavior: idempotency must come first.

## Key Findings

### Recommended Stack

Retain the framework-free stack and upgrade within the existing Ruby 3.4 line only through an approved, separately verified change. Use configured `Net::HTTP` clients with finite timeouts, JSON/YAML and `Logger` from Ruby, and filesystem primitives for the first persistence implementation. Keep dependencies minimal and introduce each one in a focused phase.

**Core technologies:**

- **CRuby 3.4.13:** runtime — current security-fixed patch in the project's existing language line; pin it in `.ruby-version` after approval.
- **Bundler 2.6.6:** dependency resolution — retain the lockfile-selected version; no major migration is needed.
- **RSpec 3.13.2:** behavior verification — extend the existing suite and preserve the educational TDD workflow.
- **Ruby standard/default libraries:** HTTP, YAML/JSON, logging, locking, temporary files, and scheduling boundaries without framework overhead.
- **BigDecimal 4.1.x:** exact target arithmetic — normalize decimal strings at boundaries and avoid `Float` threshold ambiguity.
- **RuboCop and bundler-audit:** development/CI checks — add only after a focused baseline-cleanup step, without mixing mass formatting into behavior work.

See [STACK.md](./STACK.md) for versions, compatibility, and alternatives.

### Expected Features

**Must have (table stakes):**

- Multi-stock monitoring with one explicit outcome per ticker and failure isolation for known operational errors.
- Exactly one validated percentage or absolute target per stock, with equality defined as reached and precise decimal comparison.
- Provider-independent market-data and notification failures with finite, category-specific timeout/retry behavior.
- Confirmed Telegram delivery before durable state is marked reported.
- Duplicate suppression across restarts, a documented re-arm policy, atomic state, and overlap prevention.
- A quota-aware external schedule, redacted operational events, run summary, stable exit semantics, and RSpec coverage of multi-run behavior.

**Should have (competitive):**

- Explainable per-stock outcomes such as `below_target`, `alerted`, `already_alerted`, `quote_failed`, and `delivery_failed`.
- Inspectable local-first state behind a small injected port.
- Provider-independent core rules and phase-sized RED-GREEN-REFACTOR delivery.
- A quota forecast/warning once deployment cadence is configured.

**Defer (v2+):**

- Bounded concurrency, batching, alternate providers, and database-backed state until measurements or deployment constraints require them.
- Richer target operators, hosted telemetry, charts, portfolio accounting, recommendations, and all brokerage/trading behavior.
- Exactly-once notification claims; Telegram timeouts leave an unavoidable at-least-once ambiguity without end-to-end idempotency.

See [FEATURES.md](./FEATURES.md) for the full dependency graph and prioritization.

### Architecture Approach

Evolve the repository as a small layered monolith. `bin/bot` owns environment, paths, collaborators, the process lock, invocation, and exit status. `MonitorStocks` owns collection workflow and continuation policy; `CheckStockTarget` owns the quote-decision-delivery sequence; `Stock` owns validated target values and one unambiguous predicate. BRAPI, Telegram, YAML, logs, and local state remain infrastructure adapters injected at real I/O seams.

**Major components:**

1. **`StockConfig`:** safely parse and validate the complete YAML document before side effects.
2. **`MonitorStocks`:** process stocks sequentially, rescue only stable operational errors, and return a run summary.
3. **`CheckStockTarget` and `Stock`:** coordinate one check while keeping target evaluation in the domain.
4. **Market-data and notification boundaries:** translate external failures and prevent provider details from entering application policy.
5. **`AlertStateStore`:** persist confirmed alert identity through an atomic local JSON adapter.
6. **Process lock and external scheduler:** prevent overlap and launch bounded one-shot runs without an internal daemon loop.

See [ARCHITECTURE.md](./ARCHITECTURE.md) for boundaries, data flow, and recommended structure.

### Critical Pitfalls

1. **Duplicate suppression can lose alerts or send forever** — define alert identity and restart/re-arm policy first; mark state only after confirmed delivery and update it atomically under a run lock.
2. **Generic retries can duplicate Telegram messages or exhaust BRAPI quota** — use finite timeouts and one retry owner; retry only explicitly transient quote reads and treat ambiguous notification timeouts separately.
3. **Broad failure isolation can hide bugs** — translate adapter failures into narrow types, validate before the loop, and let unexpected exceptions fail visibly.
4. **`Float` and dual nullable targets make decisions ambiguous** — normalize decimals and require exactly one target type before generating persistent alert keys.
5. **Scheduling before idempotency amplifies every defect** — keep the command one-shot, make duplicate suppression durable, then add overlap-safe external scheduling.
6. **Logs can expose tokens embedded in URLs and headers** — emit only allowlisted fields and never log raw requests, URIs, headers, bodies, environment dumps, or full HTTP exceptions.

See [PITFALLS.md](./PITFALLS.md) for warning signs and recovery strategies.

## Implications for Roadmap

Based on the research, use the following dependency-aware phase structure.

### Phase 1: BRAPI Spec Baseline

**Rationale:** Complete the already agreed, lowest-risk task before behavioral work and establish a clean GSD/TDD baseline.
**Delivers:** Deduplicated HTTP response setup in `brapi_provider_spec.rb` with no production changes; URL, authorization, error expectations, and the full suite remain green.
**Addresses:** Test maintainability and scope control.
**Avoids:** Turning a test-only refactor into an infrastructure rewrite.

### Phase 2: Target Semantics and Input Validation

**Rationale:** Persistence keys, messages, and orchestration cannot be reliable until target meaning and numeric representation are explicit.
**Delivers:** Complete YAML/domain validation, unique tickers, positive decimals, exactly one percentage or absolute target, `current_price >= threshold` equality semantics, and normalized decimal values.
**Uses:** `BigDecimal`, YAML, focused RSpec boundary examples.
**Avoids:** Float drift, both/neither-target ambiguity, and external calls made from invalid configuration.

### Phase 3: Stable Integration Errors and Transport Policy

**Rationale:** `MonitorStocks` needs a narrow, provider-independent rescue boundary before it can continue safely after per-stock failures.
**Delivers:** Typed BRAPI transport/HTTP/JSON/schema failures, stable notification failures, configured timeouts, and an explicit retry matrix with deterministic tests. Automatic Telegram retries after ambiguous delivery remain disabled.
**Addresses:** Operational resilience without swallowing defects.
**Avoids:** `rescue StandardError`, layered retries, quota storms, and provider exception leakage.

### Phase 4: Multi-Stock Orchestration

**Rationale:** With validated inputs and stable error families, collection workflow can leave `bin/bot` without guessing which exceptions are safe to continue from.
**Delivers:** Sequential `MonitorStocks`, explicit per-stock outcomes, known-failure isolation, continued processing, and a testable run summary.
**Implements:** The application-runner boundary while retaining `CheckStockTarget` as the one-stock use case.
**Avoids:** Silent skipped stocks, accidental concurrency, and hidden programming errors.

### Phase 5: Operational Contract and Repository Foundations

**Rationale:** Explicit outcomes now provide the vocabulary for useful logs, process status, CI expectations, and setup documentation.
**Delivers:** Credential-safe structured events, success/partial/total-failure exit semantics, pinned runtime guidance, README/ignore policy, CI for RSpec and approved quality/security checks, and release/license guidance.
**Addresses:** Safe unattended visibility and reproducible delivery.
**Avoids:** Token leakage, live API calls in CI, and green exits when all assets fail.

### Phase 6: Durable Alert Idempotency

**Rationale:** Periodic execution is unsafe until notification state survives restarts and delivery ordering is defined.
**Delivers:** A stable alert key, injected `AlertStateStore`, versioned atomic JSON adapter, confirmed-delivery-before-write behavior, visible corruption/write failures, and explicit restart/re-arm semantics.
**Addresses:** Repeat suppression, failed-delivery retry eligibility, target changes, and local recovery.
**Avoids:** Premature state writes, ticker-only keys, silent empty-state recovery, and partial file corruption.

### Phase 7: Quota-Aware Periodic Operation

**Rationale:** The one-shot workflow is now validated, observable, failure-isolated, and idempotent, so repeated execution will not amplify duplicate alerts.
**Delivers:** Non-blocking run locking, documented external scheduler configuration, a provider-plan-aware interval, worst-case timeout budget, overlap behavior, and operational verification.
**Addresses:** Reliable unattended execution.
**Avoids:** Internal daemon complexity, drift, overlapping writers, provider hammering, and unbounded concurrency.

### Phase Ordering Rationale

- Target rules precede durable state because normalized target identity is part of the deduplication key.
- Stable integration errors precede `MonitorStocks` because continuation is safe only for known operational failures.
- Explicit outcomes precede logs and exit policies so observability reports modeled behavior rather than arbitrary exceptions.
- Confirmed-delivery persistence precedes scheduling so recurring runs do not create alert spam or suppress undelivered alerts.
- Each phase is independently testable and deliberately preserves plain Ruby, sequential execution, and user approval before commits or material architecture changes.

### Research Flags

Phases likely needing deeper research during planning:

- **Phase 3:** Confirm current BRAPI status/rate-limit/retry contracts and Ruby `Net::HTTP` retry interaction before choosing attempt counts.
- **Phase 6:** Resolve the conflict between once-per-target and crossing-style re-arm semantics; specify atomicity, corruption recovery, file permissions, and migration behavior before implementation.
- **Phase 7:** Confirm the actual deployment host/scheduler and active BRAPI plan before setting paths, interval, quota forecast, or scheduler examples.

Phases with standard patterns (skip research-phase):

- **Phase 1:** Local RSpec refactor with fixed behavior and known acceptance checks.
- **Phase 2:** Explicit Ruby validation and decimal boundary tests are well understood once product semantics are approved.
- **Phase 4:** Sequential orchestration with narrow exception isolation follows an established application-service pattern.
- **Phase 5:** Ruby logging, process exit semantics, basic GitHub Actions, README, and ignore policy are well documented; implementation still requires credential-redaction tests.

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | HIGH | Recommendations use the inspected lockfile/project constraints and official Ruby, Bundler, RubyGems, and GitHub documentation. |
| Features | HIGH for this repository; MEDIUM for ecosystem expectations | The MVP follows current code and product scope; external comparison is used only to clarify alert semantics. |
| Architecture | HIGH | The proposal extends existing boundaries and uses standard plain-Ruby patterns rather than speculative restructuring. |
| Pitfalls | HIGH for code/Ruby risks; MEDIUM for provider operations | Failure, precision, state, and security risks are well supported; active BRAPI plan behavior still needs confirmation. |

**Overall confidence:** HIGH

### Gaps to Address

- **Re-arm policy:** Research artifacts differ between once per configured target and below-then-above crossing behavior. Make this an explicit user decision in Phase 6 before designing state.
- **BRAPI contract and plan:** Verify current quotas, batching, delay, retry guidance, and the user's active plan during Phase 3/7; do not hard-code researched free-plan assumptions.
- **Deployment target:** Choose macOS `launchd`, Linux cron/systemd timer, or another host before producing scheduler artifacts and runtime paths.
- **Exit policy:** Define whether any per-stock failure yields a nonzero exit or only total/systemic failure does; encode it with summary tests in Phase 5.
- **Quote freshness/timezone:** Decide how provider timestamps and one documented display timezone appear in alerts and logs.
- **Runtime upgrade:** Ruby 3.4.13 is recommended, but changing `.ruby-version`, dependencies, or the lockfile requires explicit approval and a clean full-suite verification.

## Sources

### Primary (HIGH confidence)

- [Ruby maintenance branches and releases](https://www.ruby-lang.org/en/downloads/branches/) — supported Ruby line and current patch rationale.
- [Ruby `Net::HTTP`](https://ruby-doc.org/3.4/stdlibs/net/Net/HTTP.html) — configured sessions, timeouts, and retry behavior.
- [Ruby `File`](https://docs.ruby-lang.org/en/3.4/File.html), [Tempfile](https://ruby-doc.org/3.4/stdlibs/tempfile/Tempfile.html), and [JSON](https://docs.ruby-lang.org/en/3.4/JSON.html) — locking and atomic local state building blocks.
- [Ruby `BigDecimal`](https://ruby-doc.org/3.4/gems/bigdecimal/BigDecimal.html) — decimal arithmetic for threshold decisions.
- [Telegram Bot API](https://core.telegram.org/bots/api#sendmessage) — notification response contract.
- [BRAPI API limits](https://brapi.dev/faq/quais-as-limitacoes) and [request accounting](https://brapi.dev/faq/como-a-api-e-calculada) — plan-dependent quota, concurrency, batching, and freshness constraints.
- [GitHub Actions Ruby guidance](https://docs.github.com/en/actions/tutorials/build-and-test-code/ruby) and [secure use reference](https://docs.github.com/en/actions/reference/security/secure-use) — CI and credential handling.
- Repository evidence: `.planning/PROJECT.md` and `.planning/codebase/` — current behavior, boundaries, constraints, and test gaps.

### Secondary (MEDIUM confidence)

- [TradingView alert documentation](https://www.tradingview.com/support/solutions/43000763312-learn-how-to-configure-alerts/) — ecosystem conventions for threshold operators and trigger frequency, not a scope target.

### Tertiary (LOW confidence)

- BRAPI-specific retry semantics beyond documented quotas — must be validated during Phase 3 rather than inferred.

---
*Research completed: 2026-12-17*
*Ready for roadmap: yes*
