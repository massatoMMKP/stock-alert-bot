---
phase: 03-stable-integration-errors-and-transport-policy
plan: 03
subsystem: infrastructure
tags: [ruby, telegram, retries, delivery-safety]
requires:
  - phase: 03-01
    provides: finite HTTP transport and semantic notification errors
provides:
  - Telegram response and transport normalization
  - duplicate-safe structured-rejection-only retry
affects: [phase-04, phase-07]
tech-stack:
  added: []
  patterns: [pre-delivery rejection proof, service-owned retry]
key-files:
  created: []
  modified:
    - lib/infrastructure/notifications/telegram_provider.rb
    - lib/infrastructure/notifications/notification_service.rb
key-decisions:
  - "Ambiguous delivery is never retried; only exact parsed 429 rejection with a bounded delay permits one resend."
patterns-established:
  - "A second send reuses the same formatted message and its failure propagates without another retry."
requirements-completed: [INTG-02, INTG-03, INTG-05]
duration: 30min
completed: 2026-12-28
---

# Phase 3 Plan 03: Telegram Translation and Safe Retry Summary

**Telegram errors are credential-safe, and only a proven pre-delivery 429 rejection can trigger one identical resend.**

## TDD checkpoints

- **RED:** The provider spec failed on the old positional `post_form` contract; the service spec failed because `sleeper:` was absent.
- **GREEN:** Provider: 27 examples, 0 failures. Provider and service: 42 examples, 0 failures. Complete suite at plan boundary: 153 examples, 0 failures.
- **REFACTOR:** Added zero-delay and second-failure boundary cases; final complete suite: 154 examples, 0 failures.
- Syntax checks and `git diff --check` passed.

## Task commits

1. `aa0500d` — Telegram RED contract.
2. `5ad7f43` — Telegram GREEN translation.
3. `b687ca1` — notification retry RED contract.
4. `c60b952` — notification retry GREEN policy.
5. `831686f` — final boundary tests, shared with plan 02.

## Deviations and issues

None beyond final edge-case coverage. No real Telegram message was sent.

## User setup required

None for automated verification. A live smoke test would send a real message and should be performed only when the operator chooses to validate deployment.

## Self-check: PASSED
