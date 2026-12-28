---
phase: 02-target-semantics-and-input-validation
plan: 01
subsystem: domain
tags: [ruby, bigdecimal, rspec, target-semantics]

requires:
  - phase: 01-brapi-spec-baseline
    provides: Stable offline provider specification baseline
provides:
  - One target-independent Stock#target_reached? predicate
  - Percentage and absolute target shapes with explicit validation
  - Two-decimal ROUND_HALF_UP target and observation normalization
affects: [stock-config, check-stock-target, notification-flow]

tech-stack:
  added: [bigdecimal 4.1.2]
  patterns:
    - Decimal conversion through numeric string representations
    - Explicit per-operation commercial rounding

key-files:
  created: [.planning/phases/02-target-semantics-and-input-validation/02-01-SUMMARY.md]
  modified: [Gemfile, Gemfile.lock, lib/domain/stock.rb, spec/domain/stock_spec.rb]

key-decisions:
  - "Stock stores one normalized monetary threshold regardless of configured target type."
  - "BigDecimal is an explicit bundled dependency because Ruby 3.4 no longer exposes it to Bundler as a default gem."

patterns-established:
  - "Target boundaries compare normalized BigDecimal monetary values with >=."
  - "Percentage precision is preserved until the calculated monetary threshold is rounded."

requirements-completed: [TARG-01, TARG-02, TARG-04, TARG-05]

duration: 8 min
completed: 2026-12-21
---

# Phase 2 Plan 1: Decimal Target Domain Summary

**One BigDecimal-backed predicate now evaluates percentage and absolute targets with validated target shapes and explicit two-decimal half-up boundaries.**

## Performance

- **Duration:** 8 min
- **Started:** 2026-12-20T23:17:00Z
- **Completed:** 2026-12-20T23:25:42Z
- **Tasks:** 2 completed
- **Files modified:** 4 implementation/dependency files, plus this summary

## Accomplishments

- Replaced the split Float-based target API with one `target_reached?` operation.
- Required exactly one complete percentage target or one absolute-price target.
- Preserved percentage precision until monetary normalization and applied `BigDecimal::ROUND_HALF_UP` to targets and observations.
- Covered equality, above, one-cent-below, half-up ties, fractional percentages, ordinary numeric observations, and invalid observations.

## RED-GREEN-REFACTOR Evidence

| Checkpoint | Command | Result |
|---|---|---|
| Environment discovery | `bundle exec rspec spec/domain/stock_spec.rb` | BLOCKED before examples because Ruby 3.4 did not expose BigDecimal to Bundler |
| RED | `bundle exec rspec spec/domain/stock_spec.rb` | Expected failure — 14 examples, 10 semantic failures |
| GREEN | `bundle exec rspec spec/domain/stock_spec.rb` | PASS — 14 examples, 0 failures |
| REFACTOR | `bundle exec rspec spec/domain/stock_spec.rb && bundle exec rspec && git diff --check` | PASS — 14 focused and 27 total examples, 0 failures; no whitespace errors |

No live BRAPI or Telegram request was made.

## Task Commits

No commits were created. The project requires separate explicit approval before changing Git history.

## Files Created/Modified

- `Gemfile` — declares BigDecimal for Bundler under Ruby 3.4.
- `Gemfile.lock` — locks BigDecimal 4.1.2 from the locally available gem set.
- `lib/domain/stock.rb` — validates target shapes, computes one normalized threshold, and compares normalized observations.
- `spec/domain/stock_spec.rb` — specifies percentage, absolute, rounding, precision, and invalid-input behavior.
- `.planning/phases/02-target-semantics-and-input-validation/02-01-SUMMARY.md` — records execution evidence.

## Decisions Made

- Keep one normalized monetary threshold inside `Stock`; callers remain target-type agnostic.
- Convert finite numeric values through their decimal string representation to avoid importing binary Float artifacts.
- Add BigDecimal explicitly to the bundle after receiving user approval because the planned standard-library-only assumption did not hold under `bundle exec` on Ruby 3.4.1.

## Deviations from Plan

### Approved Dependency Correction

**1. [Rule 3 - Blocking] Declared BigDecimal as a bundled dependency**
- **Found during:** Task 1 RED checkpoint
- **Issue:** BigDecimal 4.1.2 was installed and available to plain Ruby, but Bundler rejected `require "bigdecimal"` because Ruby 3.4 no longer treats it as a default gem.
- **Fix:** After explicit user approval, added `gem "bigdecimal", "~> 4.1"` and resolved the lockfile locally.
- **Files modified:** `Gemfile`, `Gemfile.lock`
- **Verification:** Bundled focused and complete RSpec suites pass.
- **Committed in:** Pending explicit commit approval.

**Total deviations:** 1 approved blocking fix. **Impact:** Runtime/dependency contract is now reproducible under Bundler; domain architecture and phase scope are unchanged.

## Issues Encountered

- The first RED attempt failed during test loading rather than on target semantics. Dependency correction restored the intended RED checkpoint.

## Authentication Gates

None.

## User Setup Required

None — the approved dependency was already installed locally and the lockfile resolved without network access.

## Next Phase Readiness

- The domain accepts either target shape through one predicate.
- Plan 02-02 can validate YAML values and pass accepted numerics into `Stock` as BigDecimal instances.
- Git history remains unchanged pending explicit approval.

## Self-Check: PASSED

- All declared files exist.
- All acceptance boundaries are covered through `target_reached?`.
- `price_target_reached?` no longer exists.
- Focused and complete offline suites pass, and `git diff --check` reports no errors.

---
*Phase: 02-target-semantics-and-input-validation*
*Completed: 2026-12-21*
