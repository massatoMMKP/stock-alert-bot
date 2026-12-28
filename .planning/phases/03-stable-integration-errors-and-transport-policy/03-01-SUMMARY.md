---
phase: 03-stable-integration-errors-and-transport-policy
plan: 01
subsystem: infrastructure
tags: [ruby, net-http, errors, timeouts]
requires:
  - phase: 02-target-semantics-and-input-validation
    provides: validated stock inputs
provides:
  - finite per-connection HTTP transport
  - provider-independent market and notification errors
affects: [03-02, 03-03]
tech-stack:
  added: []
  patterns: [injected HTTP class, structured semantic errors]
key-files:
  created:
    - lib/infrastructure/http/net_http_client.rb
    - lib/infrastructure/notifications/notification_errors.rb
  modified:
    - lib/infrastructure/market_data/market_data_errors.rb
key-decisions:
  - "Keep StockNotFoundError temporarily for the unmigrated BRAPI adapter; remove it in 03-02."
patterns-established:
  - "Configure timeouts and disable internal retries on each fresh Net::HTTP connection."
requirements-completed: [INTG-01, INTG-02, INTG-03]
duration: 15min
completed: 2026-12-28
---

# Phase 3 Plan 01: Shared Transport and Errors Summary

**A fresh Net::HTTP connection applies 5/5/10 second timeouts and zero internal retries; typed market and notification errors carry safe semantic fields.**

## Performance

- **Completed:** 2026-12-28T20:58:35Z
- **Tasks:** 2
- **Files modified:** 6

## TDD checkpoints

- **RED:** `bundle exec rspec` for the three new specs failed during loading because the transport and notification error files did not exist. No network request occurred.
- **GREEN:** Focused suite: 11 examples, 0 failures. Complete suite: 66 examples, 0 failures.
- **REFACTOR:** Kept a single private connection configuration method and fixed-message error subclasses; no separate refactor commit was needed.
- Ruby syntax checks: all three production files `Syntax OK`; `git diff --check` passed.

## Task Commits

1. **Specify the transport and error contract:** `7716ff1` (`test(03-01)`).
2. **Implement and refine the foundation:** `bcc8e71` (`feat(03-01)`).

## Decisions Made

`StockNotFoundError` was a temporary legacy class because the existing BRAPI adapter still raised it with a custom message. Plan 03-02 migrated that adapter to `UnknownTickerError` and removed the legacy class.

## Deviations from Plan

Preserved the legacy stock-not-found class until the dependent adapter migration so the complete suite stays green at this plan boundary.

## Issues Encountered

The first full-suite run had one failure from the old adapter passing a message to the new fixed-message class. Preserving the legacy class resolved it; the second run passed all 66 examples.

## User Setup Required

None.

## Next Phase Readiness

Plans 03-02 and 03-03 can now use the transport and error contracts.

## Self-Check: PASSED
