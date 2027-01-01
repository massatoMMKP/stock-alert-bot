# Phase 5 research

The existing monitor emits outcomes as they happen and retains safe failure reasons, but no stable error codes. Its report already counts failures; currently `bin/bot` returns 0 even when failures occur. Configuration can retain valid entries while reporting invalid ones, so the operational contract must explicitly cover that partial case without suppressing retained stocks.

ArchSpec's official getting-started guide states Ruby 3.2 or newer and documents static architecture checks; Ruby 3.4.1 meets that stated minimum. Actual installation, indexing of this repository, and detection of deliberately introduced violations remain unverified and are an explicit execution gate. See https://archspecrb.dev/getting-started/ and https://archspecrb.dev/configuration/. Verify the installed version's own documentation rather than assuming coverage of dynamic injection or `require` statements.

Bundler Audit documents `bundle-audit check --update` to update the advisory database and audit the lockfile: https://github.com/rubysec/bundler-audit. The network needed for the advisory database is separate from application tests. Fail closed if the update fails; do not silently substitute stale data.

JSON serialization and UTC ISO 8601 timestamps can use Ruby's standard library. Unexpected exception messages and backtraces may contain secrets; diagnostics must retain useful safe location/type information without printing uncontrolled exception text. The executable boundary can map errors to process statuses while the callable workflow continues to expose programming defects to tests.
