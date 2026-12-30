---
phase: 04-multi-stock-orchestration
plan: 02
subsystem: use_cases
tags: [ruby, tdd, orchestration, safe-errors]
requires:
  - phase: 04-multi-stock-orchestration
    provides: explicit single-stock success statuses from plan 01
provides:
  - ordered watchlist monitoring with incremental outcomes
  - narrow known-error isolation and credential-safe reasons
  - reconciled completed-run totals
affects: [bin-bot, operational-logging]
tech-stack:
  added: []
  patterns: [per-stock narrow rescue, callback outside rescue, derived report totals]
key-files:
  created: [lib/use_cases/monitor_stocks.rb, spec/use_cases/monitor_stocks_spec.rb]
  modified: []
key-decisions:
  - "Only known normalized error subclasses expose their fixed messages; bare and unknown subclasses receive generic reasons."
patterns-established:
  - "MonitorStocks publishes each outcome before the next check and returns a report only after normal completion."
requirements-completed: [MON-01, MON-02, MON-03, MON-04, MON-05]
duration: 12min
completed: 2026-12-29
---

# Phase 4 Plan 2: Multi-stock workflow Summary

**An ordered watchlist monitor now isolates known per-stock failures, publishes outcomes incrementally, and returns reconciled totals.**

## Performance

- **Duration:** 12 min
- **Completed:** 2026-12-28T23:15:06Z
- **Tasks:** 3
- **Files modified:** 2

## Accomplishments

- Checks every input stock once in order and publishes each completed result before the next check.
- Converts only market-data and notification error roots into distinct failure outcomes; unknown errors and callback failures propagate.
- Returns a frozen completed report with counts derived from outcomes, including both failure categories.

## TDD evidence

- Task 1 RED: `bundle exec rspec spec/use_cases/monitor_stocks_spec.rb` → 1 load error (`MonitorStocks` missing). GREEN: 2 examples, 0 failures; full suite 164 examples, 0 failures. REFACTOR review: no change warranted.
- Task 2 RED: focused suite → 10 examples, 5 expected failures (unhandled known errors and unvalidated status). GREEN: focused suite 12 examples, 0 failures; full suite 174 examples, 0 failures. REFACTOR review: no change warranted.
- Task 3 RED: focused suite → 13 examples, 1 expected failure (`Report#checked` missing). GREEN: focused suite 13 examples, 0 failures; full suite 175 examples, 0 failures. REFACTOR: extracted shared failure-outcome construction; full suite 175 examples, 0 failures; `ruby -c lib/use_cases/monitor_stocks.rb` → Syntax OK; `git diff --check` → clean.

## Task Commits

1. **Task 1:** `2795e4d` RED, `b8fe6da` GREEN.
2. **Task 2:** `7f1a5af` RED, `87568ae` GREEN.
3. **Task 3:** `18a2ec8` RED, `187447b` GREEN, `2319f72` REFACTOR.

## Decisions Made

The monitor has no provider retry or console output. A callback error remains outside the narrow rescue, so it cannot be mislabeled as a stock failure.

## Deviations from Plan

None - plan executed as written.

## Issues Encountered

None.

## User Setup Required

None.

## Next Phase Readiness

Ready for Plan 03 executable composition and presentation.

## Self-Check: PASSED

Both files exist, commits are present, and the complete offline suite passes.
