---
phase: 04
slug: multi-stock-orchestration
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-12-28
---

# Phase 4 — Validation Strategy

> Draft validation contract. Task IDs match the current plans; status changes only after execution evidence exists.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | RSpec 3.13.2 |
| **Config file** | `.rspec`, `spec/spec_helper.rb` |
| **Quick run command** | `bundle exec rspec spec/use_cases/check_stock_target_spec.rb spec/use_cases/monitor_stocks_spec.rb spec/bin/bot_spec.rb` |
| **Full suite command** | `bundle exec rspec` |
| **Baseline runtime** | 2.4 seconds wall time; 156 examples, 0 failures on 2026-12-28 |

## Sampling Rate

- **After each RED checkpoint:** Run the targeted spec and observe the expected failure.
- **After each GREEN checkpoint and task commit:** Run targeted specs; commit only after user authorization applicable to implementation.
- **After each REFACTOR checkpoint and plan wave:** Run the full suite.
- **Before verification or PR:** Run the full suite; report manual-test requirements before opening any PR.
- **Target feedback latency:** under 10 seconds for the local suite, based on the observed baseline.

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 04-01-01/02 | 01 | 1 | MON-04 | T-04-01 | Suppression does not send a duplicate notification; no log-derived state. | unit | `bundle exec rspec spec/use_cases/check_stock_target_spec.rb` | ✅ | ⬜ pending |
| 04-02-01 | 02 | 2 | MON-01 | T-04-02 | Each valid stock is checked once in order. | unit | `bundle exec rspec spec/use_cases/monitor_stocks_spec.rb` | ❌ Wave 0 | ⬜ pending |
| 04-02-02 | 02 | 2 | MON-02, MON-03, MON-04 | T-04-02, T-04-03 | Only normalized operational errors are caught; programming defects propagate; reasons are safe. | unit | `bundle exec rspec spec/use_cases/monitor_stocks_spec.rb` | ❌ Wave 0 | ⬜ pending |
| 04-02-03 | 02 | 2 | MON-05 | T-04-04 | Every valid attempted stock has one outcome and totals reconcile. | unit | `bundle exec rspec spec/use_cases/monitor_stocks_spec.rb` | ❌ Wave 0 | ⬜ pending |
| 04-03-01/02 | 03 | 3 | MON-03, MON-04, MON-05, MON-06 | T-04-03, T-04-04 | CLI emits safe partial outcomes but no final summary after unexpected error. | executable-level unit | `bundle exec rspec spec/bin/bot_spec.rb` | ✅ | ⬜ pending |

## Wave 0 Requirements

- [ ] `spec/use_cases/monitor_stocks_spec.rb` — create with the first RED test for sequential order; add failure, suppression, summary, and abort cases incrementally.
- Existing RSpec infrastructure covers all phase requirements; no dependency install or new test framework is needed.

## Manual-Only Verifications

All Phase 4 behavior can be verified offline with injected doubles and executable-level specs. No live BRAPI or Telegram test is currently required. Reassess after implementation before the PR.

## Validation Sign-Off

- [x] Final plan task IDs mapped to tests.
- [ ] All tasks have automated verification and explicit RED/GREEN/REFACTOR checkpoints.
- [ ] No three consecutive tasks without automated feedback.
- [ ] No watch-mode flags.
- [ ] Full suite green after implementation.
- [ ] Set `nyquist_compliant: true` and `wave_0_complete: true` after the missing spec exists and all checks pass.

**Approval:** pending
