# Phase 5: Operational Contract and Repository Foundations - Context

**Gathered:** 2026-12-31
**Status:** Ready for planning

<domain>
## Phase Boundary

Make runs observable and automatable, and establish reproducible setup, CI, security checks, and repository documentation. See OPS-01 through OPS-06 in the requirements.
</domain>

<decisions>
## Implementation Decisions

### CI and architecture
- **D-01:** Run the full offline RSpec suite on pull requests. Use Bundler Audit to check the complete lockfile against an updated advisory database; known vulnerabilities fail the check. Network access for advisory updates is distinct from offline application tests.
- **D-02:** Use ArchSpec to check existing architecture rules in CI. Start with domain independence from infrastructure and external technologies, and use-case independence from concrete providers. Assess which dependency-injection constraints can be verified reliably; avoid brittle rules.
- **D-03:** Required checks should block merging; verify the repository's branch protection or ruleset separately from the workflow. The user approved these tools for this phase.

### Operational events
- **D-04:** Emit one JSON object per line for operational events, including stock outcomes and the final summary. Document the event fields and values; do not expose credentials or sensitive request details.
- **D-05:** Use UTC ISO 8601 timestamps. Operational errors include a stable code and a short safe message.

### Exit status
- **D-06:** Exit 0 for success, 1 for a completed run with operational failures, 2 for startup or configuration failure, and 3 for unexpected programming errors during execution. Unexpected errors remain visible; preserve safe diagnostics.

### Documentation
- **D-07:** Use the MIT license. Document installation, configuration with fictitious values, execution, tests, architecture, release checks, and operational limitations.

### Agent discretion
- Choose precise event schemas, architecture checks, and CI configuration consistent with these decisions and existing boundaries. Investigate ArchSpec compatibility before implementation.
</decisions>

<canonical_refs>
## Canonical References

- `.planning/ROADMAP.md` — phase boundary and success criteria.
- `.planning/REQUIREMENTS.md` — OPS-01 through OPS-06.
- `.planning/PROJECT.md` — project constraints and dependency approval policy.
- `.planning/phases/04-multi-stock-orchestration/04-VERIFICATION.md` — prior phase verification.

No additional external specification was supplied.
</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `lib/use_cases/monitor_stocks.rb` produces per-stock outcomes and summary data.
- `lib/application/operational_errors.rb` defines provider-independent, credential-safe operational errors.

### Established Patterns
- The application uses plain Ruby, injected provider boundaries, and offline RSpec tests.
- `bin/bot` is the composition and process-presentation boundary.

### Integration Points
- `bin/bot` handles event presentation and process status; provider and domain boundaries must remain intact.
- `Gemfile` and `Gemfile.lock` capture dependencies; CI and documentation are phase deliverables.
</code_context>

<specifics>
## Specific Ideas

JSON logs are for operational monitoring and future machine consumption; they do not themselves create an HTTP API.
</specifics>

<deferred>
## Deferred Ideas

A frontend or HTTP API is outside this phase. Periodic scheduling and persistent alert state remain in phases 7 and 6 respectively.
</deferred>
