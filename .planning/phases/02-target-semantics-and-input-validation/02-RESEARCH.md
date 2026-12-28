---
phase: 02-target-semantics-and-input-validation
researched: 2026-12-21
status: complete
requirements: [TARG-01, TARG-02, TARG-03, TARG-04, TARG-05]
---

# Phase 2: Target Semantics and Input Validation - Research

## Research Question

What must be known to plan Phase 2 well while preserving the project's plain-Ruby architecture, user-approved configuration behavior, and explicit RED-GREEN-REFACTOR workflow?

## Summary

Implement the phase as three dependency-ordered behavioral slices:

1. Make `Stock` own one normalized target and one `target_reached?` predicate using `BigDecimal` throughout.
2. Extend `StockConfig` into a safe parse/validate/map boundary that returns every valid stock plus contextual errors for rejected entries, while reserving exceptions for file-level failures.
3. Keep `CheckStockTarget` target-type agnostic and adapt `bin/bot` to report configuration errors before iterating the retained valid stocks.

No framework, database, external validator, or new application dependency is justified. Ruby 3.4.1 already loads the bundled/default `bigdecimal` gem through `require "bigdecimal"`; the checked environment reports BigDecimal 4.1.2. The complete baseline suite currently passes with 17 examples and 0 failures.

The phase must follow `02-CONTEXT.md` where it differs from older milestone research: invalid individual entries are rejected and reported, but valid entries continue to monitoring. Only unreadable/structurally unusable YAML or a result with no valid stocks is fatal.

## Current Code Baseline

### Domain

- `Stock` currently requires `purchase_price` and `target_percentage`, optionally accepts `target_price`, and permits both target forms simultaneously.
- Percentage and absolute-price checks are split across `target_reached?` and `price_target_reached?`.
- All arithmetic currently uses ordinary Ruby numbers, so YAML floats flow into binary `Float` comparisons.

### Configuration

- `StockConfig#load` uses `YAML.safe_load_file`, fetches the top-level `stocks` key, maps every item directly, and returns only an array.
- Any parser, missing-key, type, or construction error aborts the complete load.
- `target_price`, normalization, duplicate detection, and contextual error values are absent.

### Use Case and Entry Point

- `CheckStockTarget#call` always invokes the percentage predicate.
- `bin/bot` loads configuration before constructing providers, which is a useful side-effect barrier.
- `bin/bot` expects `StockConfig#load` to return an array and has no path for nonfatal entry errors.

### Tests

- Domain, configuration, and use-case specs already mirror their production files.
- Configuration specs use real temporary YAML files; this should remain the pattern.
- Provider and use-case specs use injected doubles and make no live requests.

## Standard-Library Findings

### Safe YAML Parsing

Ruby 3.4.1 `Psych.safe_load_file` is the correct high-level boundary. It deserializes ordinary YAML scalars and collections while disallowing arbitrary classes and aliases by default. It also supplies the filename to `Psych::SyntaxError`, which supports contextual fatal messages.

Keep `safe_load_file`; do not replace it with `unsafe_load_file`, add permitted classes, or enable aliases. Validate the returned Ruby structure explicitly:

- root must be a hash;
- `stocks` must exist and be an array;
- each item must be a hash;
- scalar fields must have the user-approved Ruby/YAML types.

Psych converts normal decimal YAML scalars such as `40.1` and `12.345` to `Float`, integers to `Integer`, `.inf` to infinity, and quoted numeric values to `String`. Therefore `Numeric` alone is not sufficient: values must also be finite and strictly positive, and numeric strings must be rejected.

### Exact Decimal Conversion

`BigDecimal` provides arbitrary-precision decimal arithmetic and avoids binary `Float` boundary surprises. For the accepted YAML types:

- convert `Integer` using its decimal string representation;
- convert finite `Float` immediately through `value.to_s` and then `BigDecimal(...)`;
- never use `BigDecimal(float, precision)`, `to_f`, or mixed Float/BigDecimal arithmetic in the target decision path;
- reject nonfinite values before conversion.

`Float#to_s` on the checked Ruby 3.4.1 runtime returns the shortest round-trippable decimal representation (`10.525` becomes `"10.525"`), allowing `BigDecimal(value.to_s)` to recover the user-visible YAML decimal rather than importing the hidden binary expansion. Parsing the Psych AST solely to preserve lexical trailing zeros is unnecessary because trailing zeros do not change the configured numeric value.

### Rounding

Use explicit per-operation rounding rather than global `BigDecimal.mode` state:

```text
decimal.round(2, BigDecimal::ROUND_HALF_UP)
```

The checked runtime returns a `BigDecimal` and maps `10.525` to `10.53`. Avoid a process-global rounding-mode mutation because it would create hidden coupling between unrelated calculations and tests.

## Recommended Behavioral Design

### One Domain Predicate

Preserve `Stock` as the domain owner of target semantics and expose one target-type-independent `target_reached?(current_price)` operation. `CheckStockTarget` should not inspect YAML keys or branch on target type.

The smallest design that solves the observed ambiguity is preferable to a hierarchy of target strategy classes:

- construct a stock from one valid target definition;
- normalize and store the data needed to derive its threshold;
- compute or retain one normalized monetary threshold;
- compare a normalized observed price with `>=`.

The planner may introduce a small value object only if it materially reduces nullable-state or error duplication. It should not add provider-aware or YAML-aware behavior to the domain.

### Target Calculation

Percentage target:

```text
threshold = purchase_price * (1 + target_percentage / 100)
normalized_threshold = threshold.round(2, ROUND_HALF_UP)
```

Absolute target:

```text
normalized_threshold = target_price.round(2, ROUND_HALF_UP)
```

Observed price:

```text
normalized_current = current_price.round(2, ROUND_HALF_UP)
reached = normalized_current >= normalized_threshold
```

Preserve all percentage digits through the calculation and round only monetary values. Equality must return true. Include explicit tests around half-up ties and one-cent-below/equal/above boundaries.

### Configuration Result Instead of Silent Skipping

`StockConfig#load` needs to communicate two collections without logging inside infrastructure/domain code:

- `stocks`: fully valid `Stock` objects, in YAML order;
- `errors`: contextual validation error values/messages, in YAML order.

A small immutable result object or equivalent plain Ruby class is sufficient. The composition root can emit each error with `warn`, which writes to `stderr`, before processing valid stocks. Do not have `StockConfig` print directly.

This design distinguishes:

- **fatal document errors:** missing/unreadable file, malformed YAML, wrong root shape, missing/non-array `stocks`, or no valid stock after validation;
- **entry errors:** wrong item type, invalid/missing ticker, invalid target shape/type/range, or later duplicate.

Fatal errors stop startup with one clean contextual error. Entry errors remain observable while valid entries proceed.

### Validation Pipeline

Validate in deterministic stages so messages and duplicate behavior are stable:

1. Safely parse the YAML document.
2. Validate the root and `stocks` collection.
3. For each item with a one-based index:
   - require a hash;
   - require ticker to be a string;
   - remove whitespace and uppercase;
   - require `\A[A-Z]{4}\d{1,2}\z`;
   - validate exactly one approved target shape;
   - validate required numeric fields as finite, strictly positive `Integer`/`Float` values and reject numeric strings;
   - convert accepted numbers to `BigDecimal`;
   - construct the domain object;
   - only after the entry is otherwise valid, claim its normalized ticker in the duplicate registry.
4. If a valid ticker was already claimed, reject the later entry and reference the earlier one-based item index.
5. Return valid stocks plus errors; fail if no valid stocks remain.

The phrase “first valid occurrence wins” matters: an earlier entry with a valid-looking ticker but an invalid target must not reserve the ticker and block a later fully valid entry.

### Error Contract

Use structured error data internally where helpful, then format it at the configuration boundary. Every entry error must be able to render:

```text
{path}: item {index} ({normalized_ticker}), {field}: {reason}
```

Omit the ticker portion when normalization cannot produce a meaningful ticker. Keep runtime messages in English. Expected configuration errors are printed without stack traces; unexpected exceptions remain unrescued so Ruby preserves their stack traces.

Do not decide the exit code for partial success in this phase; `OPS-02` owns that policy in Phase 5.

## Requirement-to-Behavior Map

| Requirement | Planning implication |
|-------------|----------------------|
| TARG-01 | Cover percentage and absolute YAML shapes through `StockConfig`, `Stock`, and `CheckStockTarget`. |
| TARG-02 | Test both-target, neither-target, and incompatible-field errors with item context. |
| TARG-03 | Test fatal document errors plus retained valid stocks and ordered per-entry errors before provider interaction. |
| TARG-04 | Test normalized equality and greater-than as reached; one cent below is not reached. |
| TARG-05 | Assert `BigDecimal`, full percentage precision, two-decimal half-up normalization, and no Float comparison at the decision boundary. |

## Suggested TDD Slices

### Slice 1: Decimal Domain Target

**RED:** Add focused domain examples for percentage and absolute construction, invalid target combinations, exact equality, one cent below, half-up ties, and full percentage precision.

**GREEN:** Introduce the minimum BigDecimal-backed target representation and one predicate.

**REFACTOR:** Remove the split absolute predicate and duplicated branching only after both paths are green.

### Slice 2: YAML Validation Result

**RED:** Expand temporary-file specs for structure, types, positive finite numbers, normalization, strict ticker syntax, target shapes, duplicate order, first-valid semantics, retained valid entries, contextual errors, and fatal zero-valid-stock behavior.

**GREEN:** Add deterministic parse/validate/map behavior and a result/error contract.

**REFACTOR:** Extract small private validators or value objects only where repeated behavior is demonstrated by tests.

### Slice 3: Live Path and Side-Effect Barrier

**RED:** Add use-case examples proving one predicate supports both target types and an executable-boundary/component example proving configuration errors are emitted before any retained stock invokes market data.

**GREEN:** Wire `StockConfig` results through `bin/bot` and keep provider collaborators untouched until valid-stock iteration begins.

**REFACTOR:** Keep `bin/bot` thin without prematurely implementing Phase 4's `MonitorStocks` orchestration.

## Validation Architecture

### Test Layers

| Layer | File | Purpose |
|-------|------|---------|
| Domain unit | `spec/domain/stock_spec.rb` | Target shape, BigDecimal threshold, half-up boundaries, equality, and unified predicate. |
| Configuration component | `spec/infrastructure/stock_config_spec.rb` | Real temporary YAML parsing, entry retention/rejection, duplicate ordering, contextual errors, and fatal structure. |
| Use-case unit | `spec/use_cases/check_stock_target_spec.rb` | Both target types reach the same quote/decision/notification workflow with injected doubles. |
| Composition boundary | Existing/new focused spec around the executable seam if made testable without Phase 4 scope | Errors precede provider calls and valid stocks remain eligible. Prefer a small extracted composition function only if required for deterministic testing. |

### Fast Feedback Commands

Run the narrowest changed spec at each RED and GREEN checkpoint:

```text
bundle exec rspec spec/domain/stock_spec.rb
bundle exec rspec spec/infrastructure/stock_config_spec.rb
bundle exec rspec spec/use_cases/check_stock_target_spec.rb
```

After every completed slice and before phase completion:

```text
bundle exec rspec
git diff --check
```

### Required Boundary Cases

- `target_price` equality, one cent below, and above.
- Percentage-derived threshold equality, one cent below, and above.
- Half-up tie such as `10.525 -> 10.53`.
- Fractional percentage with more than two decimal places.
- Integer and Float YAML numerics converted to BigDecimal; quoted numeric string rejected.
- Zero, negative, infinity, missing, and wrong-type values rejected.
- Both targets, neither target, and incompatible purchase price rejected.
- Whitespace/case normalization and exact ticker regex.
- Earlier invalid duplicate does not claim the ticker; first fully valid entry does; later duplicate reports the original index.
- One invalid entry does not prevent valid entries before or after it from being returned.
- Malformed YAML and no-valid-stock results are fatal.
- No live BRAPI or Telegram calls.

### Nyquist Expectation

Every behavioral requirement has at least one automated example at the closest responsible layer. Avoid a large end-to-end subprocess test if the same side-effect barrier can be proven through a small injectable boundary; do not mock YAML parsing or decimal calculations.

## Security and Failure Considerations

- Continue using `YAML.safe_load_file` with aliases disabled and no permitted application classes.
- Treat configuration as untrusted input even though the file is local.
- Do not include environment values, provider tokens, authenticated URLs, or raw request data in validation messages.
- Avoid rescuing `StandardError`; rescue only expected file/YAML/configuration errors at the executable boundary.
- Unexpected exceptions must remain visible with stack traces.
- A maliciously huge local YAML file is outside the personal v1 threat model; do not add a streaming parser or size subsystem without evidence.

## Planning Risks and Guardrails

1. **Older research says any invalid configuration fails startup.** The newer user decision in `02-CONTEXT.md` is authoritative: entry errors are partial; structural errors are fatal.
2. **Do not let invalid entries make provider calls.** Complete parsing/validation must finish before valid-stock iteration begins.
3. **Do not implement Phase 4 early.** Per-provider failure isolation and run summaries belong to `MonitorStocks`; Phase 2 handles only configuration-entry rejection.
4. **Do not add a database.** Persistent unique ticker administration is deferred.
5. **Do not add a logger subsystem.** Use the executable's error channel now; Phase 5 owns operational logging.
6. **Do not mutate global BigDecimal rounding state.** Pass `ROUND_HALF_UP` explicitly.
7. **Do not silently coerce strings.** The user explicitly requires YAML numerics.
8. **Do not add a gem without approval.** The current Ruby runtime already provides BigDecimal; any Gemfile/lockfile change needs separate justification and authorization.

## Open Questions (RESOLVED)

No product decision blocks planning. The planner retains discretion over the small internal result/error types and whether a minimal executable seam must be extracted for deterministic side-effect-order testing.

## Sources

- [Ruby 3.4.1 Psych documentation](https://ruby-doc.org/3.4.1/exts/psych/Psych.html) — safe loading, default scalar classes, aliases, filenames, and syntax errors.
- [Ruby BigDecimal documentation](https://docs.ruby-lang.org/en/3.3/BigDecimal.html) — decimal arithmetic, string construction, rounding, finiteness, and formatting. The installed Ruby 3.4.1 runtime was also probed directly because the official 3.4 BigDecimal page was not consistently indexed.
- `.planning/research/SUMMARY.md` — milestone-level architecture and phase dependency rationale.
- `.planning/research/PITFALLS.md` — Float-boundary and dual-target failure modes.
- `.planning/research/ARCHITECTURE.md` — layered-monolith boundaries and target/configuration responsibility.
- `.planning/codebase/TESTING.md` — current RSpec, Tempfile, and test-double patterns.

---

## RESEARCH COMPLETE
