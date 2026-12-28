---
phase: 03
slug: stable-integration-errors-and-transport-policy
status: complete
nyquist_compliant: true
wave_0_complete: true
created: 2026-12-28
---

# Phase 3 — Validation Strategy

> Per-phase validation contract for stable errors, finite transports, and safe retries.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | RSpec 3.13.x |
| **Config file** | `.rspec`, `spec/spec_helper.rb` |
| **Quick run command** | `bundle exec rspec <changed spec files>` |
| **Full suite command** | `bundle exec rspec` |
| **Estimated runtime** | ~2 seconds wall clock |

## Sampling Rate

- **After every RED checkpoint:** Run the focused new/changed spec and confirm the intended failure.
- **After every GREEN checkpoint:** Run the focused new/changed specs.
- **After every plan:** Run `bundle exec rspec && git diff --check`.
- **Before `$gsd-verify-work`:** Full suite and Ruby syntax checks must be green.
- **Max feedback latency:** 5 seconds.

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 03-01-01 | 01 | 1 | INTG-03 | T-03-01, T-03-02 | Finite local settings; hidden retry disabled | unit | `bundle exec rspec spec/infrastructure/http/net_http_client_spec.rb` | ✅ | ✅ passed |
| 03-01-02 | 01 | 1 | INTG-01, INTG-02 | T-03-03 | Stable errors carry only safe semantic data | unit | `bundle exec rspec spec/infrastructure/market_data/market_data_errors_spec.rb spec/infrastructure/notifications/notification_errors_spec.rb` | ✅ | ✅ passed |
| 03-02-01 | 02 | 2 | INTG-01 | T-03-03, T-03-04 | BRAPI details and credentials do not escape | unit | `bundle exec rspec spec/infrastructure/market_data/brapi_provider_spec.rb` | ✅ | ✅ passed |
| 03-02-02 | 02 | 2 | INTG-04 | T-03-01, T-03-05 | At most two safe quote attempts | unit | `bundle exec rspec spec/infrastructure/market_data/market_data_service_spec.rb` | ✅ | ✅ passed |
| 03-03-01 | 03 | 2 | INTG-02, INTG-05 | T-03-03, T-03-06 | Telegram failures are safe and ambiguity is explicit | unit | `bundle exec rspec spec/infrastructure/notifications/telegram_provider_spec.rb` | ✅ | ✅ passed |
| 03-03-02 | 03 | 2 | INTG-05 | T-03-05, T-03-06 | Only proven pre-delivery rejection retries once | unit | `bundle exec rspec spec/infrastructure/notifications/notification_service_spec.rb` | ✅ | ✅ passed |

## Wave 0 Requirements

- [x] `spec/infrastructure/http/net_http_client_spec.rb` — new transport contract.
- [x] `spec/infrastructure/market_data/market_data_errors_spec.rb` — structured market error attributes.
- [x] `spec/infrastructure/notifications/notification_errors_spec.rb` — structured notification error attributes.

RSpec infrastructure already exists; Wave 0 means the RED test creation in Plan 03-01, not a dependency-install step.

## Manual-Only Verifications

All phase behaviors have automated offline verification. Real BRAPI and Telegram calls are intentionally excluded because they would require credentials, consume quota, create nondeterminism, and could deliver a real message.

## Validation Sign-Off

- [x] All tasks have automated verification or explicit Wave 0 test creation.
- [x] Sampling continuity: every implementation task has a focused automated command.
- [x] Wave 0 covers all missing spec files.
- [x] No watch-mode flags.
- [x] Feedback latency < 5 seconds on the current 55-example baseline.
- [x] `nyquist_compliant: true` set in frontmatter.

**Execution result:** 109 focused examples and 154 full-suite examples passed on 2026-12-28; all five changed production files passed `ruby -c`, and `git diff --check` passed.

**Post-review regression:** PR #7 added two `Net::HTTPBadResponse` normalization examples. The provider pair passed 60 examples and the complete suite passed 156 examples, with no failures. See quick task `261228-vvp`.
