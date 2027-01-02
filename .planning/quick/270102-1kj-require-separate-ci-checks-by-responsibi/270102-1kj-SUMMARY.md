---
status: complete
---

# Summary

Recorded the requirement for separately named CI jobs/checks by responsibility in both `AGENTS.md` and `.planning/PROJECT.md`. The rule also requires keeping branch protection aligned and obtaining separate authorization before changing it.

Verification: the CI rule matches in both files; `git diff --check` passed; `bundle exec rspec` passed 186 examples. No manual test is required. Commit: `ee14e20`.
