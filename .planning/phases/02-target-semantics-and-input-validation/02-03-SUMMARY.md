---
phase: 02-target-semantics-and-input-validation
plan: 03
subsystem: application
tags: [ruby, composition-root, stderr, dependency-injection, rspec]

requires:
  - phase: 02-target-semantics-and-input-validation
    provides: Validated StockConfig result and unified Stock predicate from plans 02-01 and 02-02
provides:
  - Target-independent CheckStockTarget characterization
  - Executable validation-before-side-effects barrier
  - Clean expected configuration failure handling
affects: [multi-stock-orchestration, operational-contract, provider-resilience]

tech-stack:
  added: []
  patterns:
    - Injectable executable runner within the composition root
    - Expected configuration errors return nonzero while unexpected exceptions propagate

key-files:
  created:
    - spec/bin/bot_spec.rb
    - .planning/phases/02-target-semantics-and-input-validation/02-03-SUMMARY.md
  modified:
    - bin/bot
    - spec/use_cases/check_stock_target_spec.rb

key-decisions:
  - "StockAlertBot.run is the smallest executable seam and returns a process status consumed by the script guard."
  - "Configuration entry errors are emitted before credential lookup and collaborator construction."

patterns-established:
  - "Executable files expose a testable runner and execute only when PROGRAM_NAME matches the file."
  - "Composition roots rescue named expected boundary errors only."

requirements-completed: [TARG-01, TARG-03, TARG-04]

duration: 4 min
completed: 2026-12-21
---

# Phase 2 Plan 3: Validated Executable Wiring Summary

**The executable now consumes validated configuration results, reports all entry errors before side effects, and processes both target types through one injected use case.**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-20T23:29:59Z
- **Completed:** 2026-12-20T23:34:14Z
- **Tasks:** 2 completed
- **Files modified:** 3 runtime/specification files, plus this summary

## Accomplishments

- Characterized percentage and absolute target behavior through the same `CheckStockTarget#call` path.
- Added a testable `StockAlertBot.run` seam while keeping dependency composition in `bin/bot`.
- Ensured full configuration loading and ordered stderr reporting happen before credentials, providers, or valid-stock processing.
- Converted expected fatal configuration failures into one clean message and status 1 while leaving unexpected exceptions unrescued.
- Proved retained valid stocks continue in order and rejected entries never reach the use case.

## RED-GREEN-REFACTOR Evidence

| Checkpoint | Command | Result |
|---|---|---|
| Use-case characterization | `bundle exec rspec spec/use_cases/check_stock_target_spec.rb` | PASS — 4 examples, 0 failures; production use case already satisfied the unified interface |
| Executable RED | `bundle exec rspec spec/bin/bot_spec.rb` | Expected failure — 3 examples, 3 failures because the old script treated the result as an array and executed on load |
| Executable GREEN | `bundle exec rspec spec/bin/bot_spec.rb` | PASS — 3 examples, 0 failures |
| Phase regression | `bundle exec rspec spec/domain/stock_spec.rb spec/infrastructure/stock_config_spec.rb spec/use_cases/check_stock_target_spec.rb spec/bin/bot_spec.rb` | PASS — 44 examples, 0 failures |
| Full regression | `bundle exec rspec` | PASS — 54 examples, 0 failures |
| Format | `git diff --check` | PASS — no whitespace errors |

No real credentials, BRAPI request, or Telegram request was used.

## Task Commits

No commits were created. The project requires separate explicit approval before changing Git history.

## Files Created/Modified

- `bin/bot` — exposes the injected runner, consumes `errors` before `stocks`, and handles only expected configuration failures.
- `spec/use_cases/check_stock_target_spec.rb` — proves percentage and absolute reached/below paths with injected doubles.
- `spec/bin/bot_spec.rb` — proves ordering, side-effect barriers, clean fatal handling, and unexpected error propagation.
- `.planning/phases/02-target-semantics-and-input-validation/02-03-SUMMARY.md` — records execution evidence.

## Decisions Made

- Keep `CheckStockTarget` unchanged because the existing implementation already delegates to the unified domain predicate without branching.
- Use injected classes and output callables only at the executable seam; production defaults remain the concrete adapters and ordinary `warn`/`puts` behavior.
- Return 0/1 from `StockAlertBot.run` and let the script guard call `exit`, avoiding process termination inside tests.

## Deviations from Plan

None — plan 02-03 was executed as written.

## Issues Encountered

- The executable RED initially failed while iterating the new result struct, accurately exposing the missing result wiring before the new runner seam existed.
- The generic key-link utility did not resolve the textual `StockConfig#load result` source label, but direct line evidence shows `result.errors` is fully emitted before `result.stocks.each` invokes the use case.

## Authentication Gates

None.

## User Setup Required

None.

## Next Phase Readiness

- Phase 2's YAML-to-use-case path is complete and fully covered offline.
- Phase 3 can introduce stable integration errors and bounded transport policy without changing target semantics.
- Git history remains unchanged pending explicit approval.

## Self-Check: PASSED

- Both target types use one market-data/decision/notification workflow.
- Entry errors precede credentials, provider construction, and valid-stock processing.
- Expected configuration failures are clean; unexpected exceptions propagate.
- Focused and complete suites pass, and no provider implementation or out-of-phase subsystem changed.

---
*Phase: 02-target-semantics-and-input-validation*
*Completed: 2026-12-21*
