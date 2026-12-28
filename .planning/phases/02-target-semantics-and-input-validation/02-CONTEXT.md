# Phase 2: Target Semantics and Input Validation - Context

**Gathered:** 2026-12-20
**Status:** Ready for planning

<domain>
## Phase Boundary

This phase makes target configuration unambiguous and target comparison deterministic. It supports percentage and absolute-price targets through the live YAML-to-use-case path, normalizes and validates each configured stock before any provider call for that stock, reports actionable configuration errors, and evaluates normalized monetary values precisely. It does not add provider resilience, multi-stock outcome reporting, persistent configuration, operational logging, scheduling, or database-backed administration.

</domain>

<decisions>
## Implementation Decisions

### YAML Target Contract
- **D-01:** `ticker` must be a YAML string. `purchase_price`, `target_percentage`, and `target_price` must be YAML numeric values; numeric strings are invalid.
- **D-02:** Prices and percentages must be strictly greater than zero. Zero and negative values are invalid. Phase 2 monitors appreciation only.
- **D-03:** A percentage target requires exactly `purchase_price` and `target_percentage` and forbids `target_price`.
- **D-04:** An absolute target requires exactly `target_price` and forbids `purchase_price` and `target_percentage`.
- **D-05:** Incompatible target fields cause a validation error rather than being ignored.
- **D-06:** Any positive percentage is accepted, including fractional values and values above 100; there is no artificial maximum.

### Ticker Normalization and Duplicates
- **D-07:** Remove all whitespace from a ticker and convert it to uppercase before syntax validation, duplicate detection, provider calls, and user-facing messages.
- **D-08:** A normalized ticker is valid only when it contains exactly four ASCII letters followed by one or two digits.
- **D-09:** The first valid occurrence of a normalized ticker is monitored. Later occurrences are rejected and must report which earlier item already defined the target.
- **D-10:** YAML order determines the active target when duplicates exist in this version. Removing this order dependency is explicitly deferred.

### Validation and Error Reporting
- **D-11:** Parse and validate the complete stock list before making external calls. Reject invalid stock entries while retaining all valid entries for monitoring.
- **D-12:** A malformed or structurally unreadable configuration stops the run because no reliable entries can be recovered. A configuration with no valid stocks also stops the run.
- **D-13:** A validation error includes the configuration path, one-based item position, normalized ticker when available, field, and reason.
- **D-14:** Runtime validation messages are written in English to `stderr`.
- **D-15:** Expected configuration errors use clean contextual messages without stack traces. Unexpected programming errors retain their exception and full stack trace.
- **D-16:** Exact process-exit semantics for a partially successful run are deferred to Phase 5 (`OPS-02`).

### Decimal Representation and Comparison
- **D-17:** Use Ruby standard-library `BigDecimal` for prices, percentages, calculated thresholds, and observed-price comparison; binary floating-point arithmetic must not decide target boundaries.
- **D-18:** Preserve the full configured decimal precision of `target_percentage`; round only the resulting monetary threshold.
- **D-19:** Normalize calculated target prices to two decimal places using commercial half-up rounding.
- **D-20:** Normalize observed prices to two decimal places using the same half-up policy before comparison.
- **D-21:** A target is reached when the normalized observed price is equal to or greater than the normalized target price.

### the agent's Discretion
- Internal validator/result object design, exception class names, and placement of helper methods.
- The mechanism used to convert accepted YAML numeric scalars into `BigDecimal` without allowing binary floating-point artifacts into comparisons.
- Exact English wording and punctuation, provided every error contains the context required by D-13.
- How percentage and absolute target evaluation share one domain-facing operation while preserving the existing dependency boundaries.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Product and Scope
- `.planning/PROJECT.md` — core value, architecture and technology constraints, approval policy, and the decision that each stock has exactly one target type.
- `.planning/ROADMAP.md` § Phase 2 — phase goal, dependencies, success criteria, and fixed phase boundary.

### Requirements
- `.planning/REQUIREMENTS.md` § Targets and Configuration (`TARG-01` through `TARG-05`) — required YAML paths, validation coverage, equality behavior, and deterministic decimal policy.

No external specification or ADR governs this phase; the project planning documents and decisions above are authoritative.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `lib/domain/stock.rb`: already exposes percentage-based `target_reached?` and absolute-price `price_target_reached?`, but currently stores ordinary numeric values and permits both target forms at once.
- `lib/infrastructure/stock_config.rb`: already owns `YAML.safe_load_file`, required-key extraction, and construction of `Stock` instances; it is the existing YAML adaptation boundary.
- `lib/use_cases/check_stock_target.rb`: already coordinates one quote lookup and one conditional notification through injected collaborators.
- Existing mirrored specs under `spec/domain/`, `spec/infrastructure/`, and `spec/use_cases/` provide the natural RED-GREEN-REFACTOR test locations.

### Established Patterns
- Domain code is independent of YAML, HTTP, BRAPI, and Telegram.
- External and serialization details stay behind explicit boundaries and constructor injection.
- The project uses plain Ruby and standard-library components unless a dependency receives prior justification and approval.
- Expected behavior is specified with RSpec doubles; unit tests do not call live providers.

### Integration Points
- `StockConfig#load` currently maps every YAML item directly and fails on missing keys; Phase 2 needs a result capable of retaining valid stocks and contextual entry errors.
- `Stock#target_reached?` currently follows only the percentage path, while `#price_target_reached?` is not wired into the live use case.
- `CheckStockTarget#call` currently invokes only `target_reached?`; it needs one unambiguous domain-facing target decision independent of target type.
- `bin/bot` loads configuration before constructing or calling providers, which supports validation before external I/O, but it currently expects only a stock array and has no contextual validation reporting path.

</code_context>

<specifics>
## Specific Ideas

- Percentage YAML example: `ticker`, `purchase_price`, and `target_percentage` only.
- Absolute YAML example: `ticker` and `target_price` only.
- Duplicate example: if item 1 defines `PETR4`, a later `petr4` is rejected after normalization while item 1 remains active.
- Expected duplicate message shape: `config/stocks.yml: item 2 (PETR4), ticker: target already defined by item 1`.
- Expected syntax message shape: `config/stocks.yml: item 2, ticker: invalid format; expected four letters followed by one or two digits`.

</specifics>

<deferred>
## Deferred Ideas

- Support targets for price decreases after the current milestone or product scope is complete.
- Keep production YAML outside the deployed application release so VM target updates do not require a full code deployment; define the safe update procedure in an operational phase.
- Evaluate an eligible Google Cloud Compute Engine `e2-micro` deployment, budget alerts, scheduler configuration, and recovery procedures in Phase 7.
- Replace order-dependent YAML duplicate handling with persistent unique-ticker storage and explicit target-update operations in a future version. A database requires a corresponding CLI, API, or interface and remains outside this phase.
- Add credential-safe operational logging for calls, outcomes, durations, and run summaries in Phase 5.
- Consider a diagnostic mode such as `DEBUG=1` that includes stack traces for expected operational errors.
- Define partial-success process exit codes in Phase 5 under `OPS-02`.

</deferred>

---

*Phase: 02-target-semantics-and-input-validation*
*Context gathered: 2026-12-20*
