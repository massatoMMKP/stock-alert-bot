# Phase 3: Stable Integration Errors and Transport Policy - Research

**Researched:** 2026-12-28
**Domain:** Ruby HTTP adapter failure contracts, finite timeouts, and bounded retries
**Confidence:** HIGH

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- Use small provider-independent market-data and notification error hierarchies; HTTP errors may carry status, but policy must not parse provider-specific classes or message text.
- BRAPI remains on the Gratuito plan. A quote may make at most two attempts and retries only transport failures, timeouts, HTTP 429, and HTTP 500/502/503/504.
- Quote failures that are deterministic, including 400/401/403/404, unknown ticker, and invalid JSON/schema, are never retried. A usable bounded `Retry-After` is honored for 429.
- BRAPI and Telegram use explicit per-connection timeouts: 5 seconds to connect, 5 seconds to write, and 10 seconds to read.
- Telegram timeout, transport interruption, unreadable response, and generic rejection are never retried because delivery may be ambiguous. Only a structured pre-delivery rejection with usable `retry_after` may be retried, once.
- Errors and diagnostics must not expose tokens, chat IDs, authenticated URLs, raw provider bodies, headers, or environment contents.
- All tests remain offline; domain and use-case code remain independent of provider, HTTP, and JSON details.

### The Agent's Discretion
- Exact class/module names and namespace layout.
- Whether retry policy stays in the existing service wrappers or a focused policy object.
- Credential-safe English error wording and the bounded non-429 delay.

### Deferred Ideas (OUT OF SCOPE)
- Multi-stock continuation, per-stock outcomes, and run summaries (Phase 4).
- Exit semantics, logging, CI, and delivery documentation (Phase 5).
- Batching, alternate providers, scheduling cadence, and quota forecasting.
</user_constraints>

<architectural_responsibility_map>
## Architectural Responsibility Map

Single-process CLI application. Responsibilities remain separated inside the backend process:

| Capability | Primary owner | Secondary owner | Rationale |
|------------|---------------|-----------------|-----------|
| Socket configuration and request execution | shared infrastructure transport | composition defaults | Both adapters need identical finite per-connection settings without global mutation. |
| Provider response interpretation | concrete provider adapter | provider error contract | Only the adapter knows BRAPI or Telegram HTTP/JSON shapes. |
| Retry eligibility and attempt cap | existing service wrapper | typed provider errors | Services can act on semantic errors without learning provider payloads. |
| Target and notification workflow | use case/domain | — | These layers remain unchanged and unaware of HTTP/retry details. |
</architectural_responsibility_map>

<research_summary>
## Summary

Ruby's `Net::HTTP` supports connection-local `open_timeout`, `write_timeout`, `read_timeout`, and `max_retries`. In the active Ruby 3.4.1 / net-http 0.9.1 runtime, all three timeouts default to 60 seconds and `max_retries` defaults to 1. The convenience class methods currently used by the providers do not expose the desired request object and connection configuration cleanly. A small injected `NetHttpClient` should create a fresh connection, enable TLS from the URI, apply 5/5/10 second limits, set `max_retries = 0`, and execute GET or form POST requests. Disabling the library retry is essential: otherwise an idempotent GET may be attempted again below the application's explicit two-attempt policy.

Adapters should translate only a narrow allowlist of timeout/transport exceptions and provider response failures into stable typed errors. They must not rescue `StandardError`, because programming defects need to remain visible. Retry policy belongs in `MarketDataService` and `NotificationService`: each service already represents the application-facing integration boundary and is currently a pass-through. A one-second deterministic quote backoff and a ten-second maximum accepted provider delay keep waits bounded; an injected sleeper makes every branch fast and deterministic in specs.

Telegram differs from quote retrieval because a repeated POST can duplicate an alert. The provider may mark only a successfully parsed, structured rate-limit rejection with a non-negative numeric `retry_after` as eligible for another attempt. The notification service retries that semantic rejection once when the delay is at most ten seconds; it does not catch timeout, transport, HTTP, malformed response, or generic rejection errors for retry.

**Primary recommendation:** centralize finite socket configuration in one injectable standard-library transport, translate provider details at each adapter, and let each existing service own exactly one bounded semantic retry loop.
</research_summary>

<standard_stack>
## Standard Stack

### Core
| Library | Version | Purpose | Why Standard Here |
|---------|---------|---------|-------------------|
| Ruby | 3.4.1 | Runtime and exception model | Project runtime. |
| net-http | 0.9.1 | HTTPS requests and per-connection timeout/retry controls | Already used; standard-library ecosystem; no new dependency. |
| json | Ruby stdlib | Decode provider responses | Already used by both adapters. |
| RSpec | 3.13.x | Offline behavior and interaction tests | Existing test framework and conventions. |

### Supporting
| Library | Purpose | When to Use |
|---------|---------|-------------|
| URI | Endpoint parsing and request paths | Every outbound request. |
| OpenSSL (loaded by Net::HTTP) | TLS transport exceptions | Classify SSL connection failures as transport failures. |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| Small `NetHttpClient` | Repeat connection setup in both providers | Less code initially, but duplicates security-sensitive timeout and hidden-retry controls. |
| Existing services as retry owners | New generic retry framework | A framework adds abstraction before a third policy exists and risks treating GET and POST safety alike. |
| Standard library | Faraday/HTTPX/retry gem | Better middleware ecosystems, but unnecessary dependency and approval cost for two synchronous calls. |

**Installation:** no Gemfile change is required.
</standard_stack>

<architecture_patterns>
## Architecture Patterns

### System Architecture Diagram

```text
bin/bot
  |
  +--> MarketDataService -- typed retry policy --> BrapiProvider
  |                                                  |
  |                                             NetHttpClient --> BRAPI
  |
  +--> NotificationService -- safe retry policy --> TelegramProvider
                                                     |
                                                NetHttpClient --> Telegram

Provider JSON/HTTP details stop at each provider.
Only stable semantic errors cross into the service layer.
```

### Recommended Project Structure

```text
lib/infrastructure/
├── http/net_http_client.rb
├── market_data/
│   ├── market_data_errors.rb
│   ├── brapi_provider.rb
│   └── market_data_service.rb
└── notifications/
    ├── notification_errors.rb
    ├── telegram_provider.rb
    └── notification_service.rb
```

### Pattern 1: Per-connection transport configuration
Create a new `Net::HTTP` instance for the URI host/port, set TLS and all finite limits, set `max_retries = 0`, then issue the request. Do not mutate `Net::HTTP.default_configuration`.

### Pattern 2: Semantic exception translation
Providers rescue explicit timeout classes before the explicit transport allowlist, parse successful bodies defensively, and raise provider-independent errors with safe fixed wording and optional structured attributes such as `status` or `retry_after`. Use `cause: nil` for normalized external failures so a low-level exception cannot reintroduce credential-bearing detail through diagnostics.

### Pattern 3: Service-owned bounded retry
The service executes once, catches only approved typed failures, computes a delay, sleeps through an injected callable, and executes once more. There is no loop with an unbounded condition and no retry in the provider or transport.

### Anti-Patterns to Avoid
- Retaining `Net::HTTP`'s default `max_retries = 1` underneath `MarketDataService`; this creates hidden layered attempts.
- Retrying Telegram timeout or connection errors; a response may have been lost after delivery.
- Parsing exception message strings to decide retry safety.
- Broadly rescuing `StandardError`, `Timeout::Error`, or JSON/key failures outside the adapter branch being translated.
- Including request URIs, response bodies, headers, tokens, or chat IDs in normalized errors.
</architecture_patterns>

<dont_hand_roll>
## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Socket deadlines | Threads or process alarms | `Net::HTTP` timeout setters | Native controls apply at the correct I/O stages. |
| HTTP form encoding | Manual query-string concatenation | `Net::HTTP::Post#set_form_data` | Correct escaping and content type. |
| Generic retry DSL | Configurable retry engine | Two-attempt service method | Policies intentionally differ for GET and Telegram POST. |
| JSON parsing | Regex/provider-body inspection | `JSON.parse` plus shape validation | Correct syntax handling and explicit schema checks. |

**Key insight:** the difficult part is not retry looping; it is preserving delivery semantics, attempt accounting, and credential-safe error boundaries.
</dont_hand_roll>

<common_pitfalls>
## Common Pitfalls

### Pitfall 1: Hidden retries exceed the cap
**What goes wrong:** One service retry plus the transport default can produce more than two network attempts.
**How to avoid:** Set `Net::HTTP#max_retries = 0` and assert it in the transport spec.

### Pitfall 2: Telegram duplicate delivery
**What goes wrong:** Retrying an ambiguous POST can send the same alert twice.
**How to avoid:** Retry only a provider-normalized structured rejection carrying a usable delay; propagate every ambiguous class immediately.

### Pitfall 3: Invalid response leaks as implementation exceptions
**What goes wrong:** `JSON::ParserError`, `KeyError`, `TypeError`, or nil traversal escapes the adapter.
**How to avoid:** Validate the exact response shape and translate only parsing/schema failures into invalid-response errors.

### Pitfall 4: Credential leakage through diagnostic chains
**What goes wrong:** Safe top-level wording still has a low-level cause or inspected URI containing a bot token.
**How to avoid:** Fixed messages, no raw payload/request interpolation, and normalized raises with `cause: nil`.

### Pitfall 5: Sleeping on unusable provider delays
**What goes wrong:** Invalid, negative, or long delays block a one-shot run.
**How to avoid:** Accept finite non-negative numeric seconds only, cap accepted delays at ten seconds, and fail immediately otherwise.
</common_pitfalls>

<code_examples>
## Code Examples

### Explicit connection settings
```ruby
http = Net::HTTP.new(uri.host, uri.port)
http.use_ssl = uri.scheme == "https"
http.open_timeout = 5
http.write_timeout = 5
http.read_timeout = 10
http.max_retries = 0
```
Source: Ruby `Net::HTTP` official API and the active net-http 0.9.1 implementation.

### Telegram structured retry metadata
```json
{
  "ok": false,
  "error_code": 429,
  "parameters": { "retry_after": 3 }
}
```
Source: Telegram Bot API `ResponseParameters` contract.
</code_examples>

<validation_architecture>
## Validation Architecture

- Transport specs prove TLS selection, GET/form POST construction, 5/5/10 values, and `max_retries = 0` using injected doubles.
- Provider specs prove every semantic error class and safe attribute without network access or real credentials.
- Service specs count attempts and sleeper calls for every retryable and non-retryable branch.
- Focused specs run after each RED/GREEN task; the complete 55-example baseline plus new examples runs after each plan.
- All behavior is automatable; no live provider or manual credential check is required in this phase.
</validation_architecture>

<open_questions>
## Open Questions

None blocking. Provider policies can change, so implementation should rely only on the documented fields and fail closed when retry metadata is absent or unusable.
</open_questions>

<sources>
## Sources

### Primary (HIGH confidence)
- https://docs.ruby-lang.org/en/master/Net/HTTP.html — per-connection timeout and retry controls.
- Active Ruby 3.4.1 net-http 0.9.1 source — verified defaults: 60-second open/read/write timeouts and one internal retry.
- https://core.telegram.org/bots/api — unsuccessful response and `ResponseParameters.retry_after` structure.
- https://brapi.dev/docs — quote endpoint and HTTP/rate-limit behavior.
- https://brapi.dev/faq/quais-as-limitacoes — Gratuito-plan quota, one-request concurrency, one-ticker calls, and freshness constraints.
</sources>

<metadata>
## Metadata

**Research scope:** Ruby transport controls, typed boundary errors, GET retry safety, Telegram delivery ambiguity, and offline testing.

**Confidence breakdown:**
- Standard stack: HIGH — verified against the installed runtime and lockfile.
- Architecture: HIGH — extends existing injected provider/service boundaries.
- Pitfalls: HIGH — derived from runtime defaults and delivery semantics.
- Provider behavior: HIGH for documented shapes; fail-closed handling covers undocumented variation.
</metadata>

---
*Phase: 03-stable-integration-errors-and-transport-policy*
*Research completed: 2026-12-28*
