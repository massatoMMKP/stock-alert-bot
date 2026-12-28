---
phase: 02
slug: target-semantics-and-input-validation
status: draft
nyquist_compliant: true
wave_0_complete: true
created: 2026-12-21
---

# Phase 02 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | RSpec 3.13.2 |
| **Config file** | `.rspec`, `spec/spec_helper.rb` |
| **Quick run command** | `bundle exec rspec <changed spec file>` |
| **Full suite command** | `bundle exec rspec` |
| **Estimated runtime** | < 2 seconds on the checked development environment |

---

## Sampling Rate

- **After every RED checkpoint:** Run the narrow spec named by the task and record the expected failure.
- **After every GREEN checkpoint:** Re-run the same narrow spec and require zero failures.
- **After every REFACTOR checkpoint:** Run the narrow spec plus every directly affected neighboring spec.
- **After every plan wave:** Run `bundle exec rspec` and `git diff --check`.
- **Before `$gsd-verify-work`:** The complete suite must be green with no live BRAPI or Telegram calls.
- **Max feedback latency:** 5 seconds.

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 02-01-01 | 01 | 1 | TARG-04, TARG-05 | T-02-01 | Nonfinite/binary-float input cannot change a target boundary | domain unit | `bundle exec rspec spec/domain/stock_spec.rb` | ✅ | ⬜ pending |
| 02-01-02 | 01 | 1 | TARG-01, TARG-02 | T-02-01 | One validated target shape owns one predicate | domain unit | `bundle exec rspec spec/domain/stock_spec.rb` | ✅ | ⬜ pending |
| 02-02-01 | 02 | 2 | TARG-01, TARG-02, TARG-03 | T-02-02 | YAML remains safely loaded; arbitrary classes and aliases stay disabled | component | `bundle exec rspec spec/infrastructure/stock_config_spec.rb` | ✅ | ⬜ pending |
| 02-02-02 | 02 | 2 | TARG-03 | T-02-03 | Invalid entries cannot trigger provider calls or suppress valid entries | component | `bundle exec rspec spec/infrastructure/stock_config_spec.rb` | ✅ | ⬜ pending |
| 02-03-01 | 03 | 3 | TARG-01, TARG-04 | T-02-03 | Both target types use the same injected quote/notification workflow | use-case unit | `bundle exec rspec spec/use_cases/check_stock_target_spec.rb` | ✅ | ⬜ pending |
| 02-03-02 | 03 | 3 | TARG-03 | T-02-03 | Contextual errors are emitted before retained valid stocks are processed | composition/component | `bundle exec rspec` | ❌ W0 only if planner introduces a new boundary spec | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

Existing RSpec infrastructure and the three primary spec files cover the phase. If planning introduces a small testable composition boundary for `bin/bot`, its mirrored spec must be created in the same TDD task before production wiring; no framework or dependency installation is required.

---

## Required Automated Behaviors

### Domain boundaries

- Percentage and absolute targets both use `BigDecimal`-backed comparison.
- Equality and values above the normalized target are reached; one cent below is not reached.
- `10.525` normalizes to `10.53` with `BigDecimal::ROUND_HALF_UP`.
- Percentage precision is preserved until the monetary threshold is rounded.

### Configuration boundaries

- Real temporary YAML files cover Integer/Float numeric scalars, quoted numeric strings, zero, negative, infinity, missing fields, wrong types, both targets, and neither target.
- Tickers are whitespace-stripped, uppercased, and matched against four ASCII letters plus one or two digits.
- First fully valid duplicate wins; a prior invalid entry does not reserve the ticker.
- Invalid entries before, between, and after valid entries produce ordered contextual errors while valid stocks remain available.
- Malformed YAML, invalid root/collection structure, and zero valid stocks are fatal.

### Live-path boundaries

- Configuration validation completes before the first market-data call.
- No market-data or notification double receives a call for a rejected entry.
- Percentage and absolute targets follow the same `CheckStockTarget` entry method.

---

## Manual-Only Verifications

All Phase 2 behaviors have automated verification. Real BRAPI and Telegram calls are prohibited during this phase's tests.

---

## Validation Sign-Off

- [x] All anticipated tasks have a narrow automated command or an explicit same-task spec dependency.
- [x] Sampling continuity: no three consecutive tasks lack automated verification.
- [x] Existing infrastructure covers Wave 0; conditional composition spec creation is paired with its production task.
- [x] No watch-mode flags.
- [x] Expected feedback latency is below 5 seconds.
- [x] `nyquist_compliant: true` set in frontmatter.

**Approval:** pending plan verification
