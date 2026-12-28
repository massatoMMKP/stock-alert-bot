---
id: 261228-vvp
type: quick
status: complete
phase: 03-stable-integration-errors-and-transport-policy
---

# Normalize malformed HTTP responses in both providers

Address the review comment on PR #7 without changing transport policy, service retry rules, or public interfaces.

## Task 1 — RED: specify the missing boundary

Files: `spec/infrastructure/market_data/brapi_provider_spec.rb`, `spec/infrastructure/notifications/telegram_provider_spec.rb`.

Add an offline `Net::HTTPBadResponse` example for each provider. Inject a fake exception whose message contains credential, destination/ticker, and raw response markers. Require the existing provider-independent invalid-response class, fixed safe message, and nil cause. Run the two focused specs and confirm only the new examples fail.

## Task 2 — GREEN and REFACTOR: normalize explicitly

Files: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`.

Rescue only `Net::HTTPBadResponse` and raise the corresponding invalid-response error with `cause: nil`. Keep it outside timeout/transport categories; service policies must therefore perform no retry. Run focused specs, the full suite, Ruby syntax checks, and `git diff --check`. Commit tests and implementation separately on the code PR branch. Record the result in a summary on the documentation PR branch.

## Acceptance

- Malformed HTTP protocol responses cannot surface raw exception details.
- Neither quote nor message delivery retries this new invalid-response case.
- No real API call or new dependency is introduced.
