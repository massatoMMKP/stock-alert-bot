# Phase 1: BRAPI Spec Baseline - Context

**Gathered:** 2026-12-18
**Status:** Ready for planning

<domain>
## Phase Boundary

Refactor only `spec/infrastructure/market_data/brapi_provider_spec.rb` to remove its duplicated default HTTP response setup while preserving every existing behavior, request expectation, error assertion, and production file unchanged. Verify the focused spec and then the complete RSpec suite.

</domain>

<decisions>
## Implementation Decisions

### Repository Test Style
- **D-01:** Follow the established style of the existing infrastructure specs rather than introducing a new testing pattern.
- **D-02:** Keep RSpec's current `subject`, `let`, `context`, `it`, ordinary HTTP/response doubles, and pre-call message-expectation style.
- **D-03:** Do not introduce spies, new shared helpers, verifying doubles, or additional abstractions in this phase.

### Shared Response Setup
- **D-04:** Add one `before` block directly inside `describe "#price_for"` that stubs `http_client.get_response` to return the context-sensitive `response` value.
- **D-05:** Remove only the two duplicated `allow(http_client).to receive(:get_response).and_return(response)` blocks from the HTTP-error and no-stock-data examples.

### Request Expectations
- **D-06:** Preserve the successful no-token example's complete `expect(...).to receive(:get_response).with(URI(...)).and_return(response)` chain.
- **D-07:** Preserve the token example's complete request expectation, including the exact Authorization header and returned response.
- **D-08:** Preserve all existing error classes and messages without rewriting assertions.

### Scope and Verification
- **D-09:** Do not rename examples, reorganize contexts, change doubles, or edit production code as part of this phase.
- **D-10:** Run `bundle exec rspec spec/infrastructure/market_data/brapi_provider_spec.rb` first, followed by `bundle exec rspec`.
- **D-11:** Report the real command results and request explicit user approval before any commit.

### the agent's Discretion
No material discretion remains. Formatting should match the surrounding file and established two-space Ruby style.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase Scope and Acceptance
- `.planning/ROADMAP.md` — Defines the Phase 1 goal, boundary, dependencies, and success criteria.
- `.planning/REQUIREMENTS.md` — Defines `TEST-01`, `TEST-02`, and `TEST-03` and their traceability to Phase 1.
- `.planning/PROJECT.md` — Defines the educational workflow, scope discipline, testing rules, and approval requirement for commits.

### Target Spec
- `spec/infrastructure/market_data/brapi_provider_spec.rb` — The only source file to change; contains the duplicated error-example stubs and request expectations that must be preserved.

### Repository Test Patterns
- `spec/infrastructure/market_data/market_data_service_spec.rb` — Shows the existing pre-call `expect(...).to receive` delegation style.
- `spec/infrastructure/notifications/notification_service_spec.rb` — Shows existing `subject`, `let`, double, and message-expectation conventions.
- `spec/infrastructure/notifications/telegram_provider_spec.rb` — Closest provider-spec analogue; demonstrates context-specific responses, explicit successful-request expectations, and `allow` setup for error behavior.
- `.planning/codebase/TESTING.md` — Captures the repository-wide RSpec structure, mocking conventions, and verification commands.
- `.planning/codebase/CONVENTIONS.md` — Captures two-space formatting and multiline expectation style.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `let(:response)` in `spec/infrastructure/market_data/brapi_provider_spec.rb`: already provides a successful default and is overridden inside error contexts, so the shared `before` can remain context-sensitive without new helpers.
- Injected `http_client` double: isolates every provider example from real network calls and supports the existing request expectations.

### Established Patterns
- Successful provider and service examples use pre-call `expect(...).to receive(...).with(...).and_return(...)` when request arguments or delegation are part of the behavior.
- Error examples use `allow(...).to receive(...)` only as setup before asserting the raised error.
- Infrastructure specs prefer local `let` values and small contexts over shared examples or helper modules.

### Integration Points
- The shared setup belongs inside `describe "#price_for"`; no production integration point changes.
- RSpec's context-specific `let(:response)` overrides allow the same `before` to return the appropriate response for each example.

</code_context>

<specifics>
## Specific Ideas

The user explicitly requested that the refactor follow the patterns used by the other tests. The intended edit is deliberately mechanical: centralize the default response stub, retain explicit request expectations, and change nothing else.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 1-BRAPI Spec Baseline*
*Context gathered: 2026-12-18*
