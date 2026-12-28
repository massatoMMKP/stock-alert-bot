---
phase: 03-stable-integration-errors-and-transport-policy
plan: 02
subsystem: infrastructure
tags: [ruby, brapi, retries, errors]
requires:
  - phase: 03-01
    provides: finite HTTP transport and semantic market-data errors
provides:
  - BRAPI response and transport normalization
  - one bounded quote retry for approved transient failures
affects: [03-03, phase-04]
tech-stack:
  added: []
  patterns: [provider-owned error translation, service-owned retry]
key-files:
  created: []
  modified:
    - lib/infrastructure/market_data/brapi_provider.rb
    - lib/infrastructure/market_data/market_data_service.rb
    - lib/infrastructure/market_data/market_data_errors.rb
key-decisions:
  - "Only transport, timeout, HTTP 500/502/503/504, and HTTP 429 with a bounded delay permit one quote retry."
patterns-established:
  - "The adapter makes one request; the application service owns its sole optional retry."
requirements-completed: [INTG-01, INTG-03, INTG-04]
duration: 35min
completed: 2026-12-28
---

# Phase 3 Plan 02: BRAPI Translation and Quote Retry Summary

**BRAPI failures now become safe market-data errors, and only approved transient quote failures receive one bounded retry.**

## TDD checkpoints

- **RED:** The new provider contract failed on the old `get_response` call; the service spec failed because `sleeper:` was absent.
- **GREEN:** Provider: 30 examples, 0 failures. Provider and service: 55 examples, 0 failures. Complete suite at plan boundary: 116 examples, 0 failures.
- **REFACTOR:** Parsing and header helpers stayed private. Removed the temporary `StockNotFoundError` class after adapter migration. Final complete suite: 154 examples, 0 failures.
- Syntax checks and `git diff --check` passed.

## Task commits

1. `fc844e0` — BRAPI RED contract.
2. `3b14759` — BRAPI GREEN translation.
3. `be793c8` — quote retry RED contract.
4. `0bab24a` — quote retry GREEN policy.
5. `831686f` — final refactor and boundary tests, shared with plan 03.

## Deviations and issues

An initial sequential RSpec stub overrode its predecessor; it was corrected with `and_invoke` so attempt counts actually test the retry path. No new dependency or network access was introduced.

## User setup required

None for automated verification. Real BRAPI calls remain outside the test suite.

## Self-check: PASSED
