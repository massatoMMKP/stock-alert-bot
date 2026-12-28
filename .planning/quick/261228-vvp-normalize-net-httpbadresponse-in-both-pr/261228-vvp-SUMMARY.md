---
id: 261228-vvp
status: complete
date: 2026-12-28
code_pr: 7
---

# Malformed HTTP response normalization

The PR #7 review comment was valid: `Net::HTTPBadResponse` could escape before either provider validated a response, including provider-controlled content in its message. Both adapters now translate it to their fixed-message invalid-response error with `cause: nil`. Neither service retries that error class.

## TDD checkpoints

- **RED:** Two new offline examples failed as expected; 60 focused examples, 2 failures. Each failure exposed the original fake-secret-bearing `Net::HTTPBadResponse`.
- **GREEN:** 60 focused examples, 0 failures; full suite 156 examples, 0 failures.
- **REFACTOR:** A dedicated rescue in each provider was the smallest clear implementation; no further refactor was needed.
- Both changed production files passed `ruby -c`; `git diff --check` passed.

## Commits

- `aef6a84` — RED tests on the code PR branch.
- `f7bd658` — provider normalization on the code PR branch.

## Manual testing

None required. No live API call or Telegram message was made.
