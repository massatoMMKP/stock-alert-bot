# Phase 5 research

The existing monitor emits outcomes as they happen and retains safe failure reasons, but no stable error codes. Its report already counts failures; currently `bin/bot` returns 0 even when failures occur. Configuration can retain valid entries while reporting invalid ones, so the operational contract must explicitly cover that partial case without suppressing retained stocks.

ArchSpec's official getting-started guide states Ruby 3.2 or newer and documents static architecture checks; Ruby 3.4.1 meets that stated minimum. Actual installation, indexing of this repository, and detection of deliberately introduced violations remain unverified and are an explicit execution gate. See https://archspecrb.dev/getting-started/ and https://archspecrb.dev/configuration/. Verify the installed version's own documentation rather than assuming coverage of dynamic injection or `require` statements.

Bundler Audit documents `bundle-audit check --update` to update the advisory database and audit the lockfile: https://github.com/rubysec/bundler-audit. The network needed for the advisory database is separate from application tests. Fail closed if the update fails; do not silently substitute stale data.

JSON serialization and UTC ISO 8601 timestamps can use Ruby's standard library. Unexpected exception messages and backtraces may contain secrets; diagnostics must retain useful safe location/type information without printing uncontrolled exception text. The executable boundary can map errors to process statuses while the callable workflow continues to expose programming defects to tests.

## Execution finding: ArchSpec import coverage

Installed ArchSpec 1.3.1 with Ruby 3.4.1. A temporary domain reference to `BrapiProvider` and a temporary use-case reference to `TelegramProvider` each caused `bundle exec archspec check` to exit 1. A temporary domain reference to `JSON` also exited 1. However, a domain file containing only `require "json"` exited 0; `cannot_call :require` also rejected the existing legitimate `require "bigdecimal"`. The checker reported unresolved constants and unknown receivers. The temporary probes were removed. The current draft rules detect selected static constant references, not all imports or dynamic dependency injection. Plan 02 explicitly requires stopping for resolution rather than claiming an unenforced boundary.

The user approved a supplemental Ripper-based offline spec for literal imports and the addition of RuboCop. The spec allows the domain's `bigdecimal` import, rejects out-of-bound domain imports and concrete provider imports in use cases, and rejects dynamic `require` calls. ArchSpec and the spec do not prove all possible runtime dependency injection or metaprogramming behavior.

RuboCop 1.93.0's default ClassLength, ModuleLength, MethodLength, and CyclomaticComplexity checks found 14 offenses in 13 production files. `StockConfig` was the only class over the default class limit, at 125 lines against 100. The initial CI policy enables only class and module length at 130 lines; method and complexity metrics remain informational until evaluated separately.

Read-only GitHub API queries returned `Branch not protected` for main and an empty repository ruleset list. This does not establish organization-level policies. The workflow alone does not enforce required checks; a separately authorized protection change is needed.

After the user authorized protection and requested separate checks, GitHub Actions reported Tests, Architecture, RuboCop and Dependency audit passing on PR #14. Branch protection was configured to require all four checks with an up-to-date branch, including for administrators; the API confirmed the settings.
