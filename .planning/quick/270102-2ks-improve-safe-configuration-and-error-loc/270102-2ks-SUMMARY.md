---
status: complete
---

# Summary

Addressed two PR #14 review comments: startup errors now distinguish a missing file, invalid YAML and no valid stocks using safe codes and messages; unexpected errors include a relative source file and line only when their first frame matches the explicit project-file allowlist. Other exceptions and untrusted locations retain safe generic output. Updated README and recorded error-code/message mapping alignment as a later task. The separate composition-root task remains in PR #16.

## Verification

- RED: focused configuration and executable specs: 38 examples, 3 failures for missing error types. GREEN: 38 examples, 0 failures; full suite 201 examples, 0 failures.
- RED: location specs: 2 examples, 1 failure for missing trusted location. GREEN: `bundle exec rspec spec/bin/bot_spec.rb` 15 examples, 0 failures; `bundle exec rspec` 203 examples, 0 failures.
- `bundle exec rubocop lib bin/bot --cache false`: 13 files, no offenses; `bundle exec archspec check`: passed with analysis gaps reported; `git diff --check`: passed.
- No live API or manual test is required. GitHub CI runs on the fix PR.

Implementation commits on the phase 5 branch: 590d747 and 669fbd6. The initially separate PR #17 was closed after its changes were transferred to PR #14.
