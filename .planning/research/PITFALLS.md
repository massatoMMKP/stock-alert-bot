# Pitfalls Research

**Domain:** Plain-Ruby periodic financial price-alert bot (BRAPI to Telegram)
**Researched:** 2026-12-17
**Confidence:** HIGH for codebase-specific risks and Ruby transport behavior; MEDIUM for provider operational behavior not contractually documented by BRAPI

## Critical Pitfalls

### Pitfall 1: Duplicate suppression that loses alerts or sends them forever

**What goes wrong:**
The bot either sends the same alert on every polling cycle, or marks an alert as delivered before Telegram confirms it and permanently loses the notification. A restart can also forget in-memory state and resend every active target. Concurrent runs may both observe "not sent" and deliver duplicates.

**Why it happens:**
Deduplication is treated as a boolean attached only to a ticker. That does not identify which target fired, whether the target definition changed, whether delivery was merely attempted or confirmed, or whether the price crossed back below the threshold and re-armed. Persisting before delivery favors loss; persisting after delivery without atomicity favors duplicates. Exactly-once delivery cannot be inferred from an ambiguous network timeout.

**How to avoid:**
Define the alert lifecycle before implementing storage: level-triggered versus crossing-triggered, re-arm policy, restart policy, and behavior after a target edit. Use an event identity such as ticker + target type + normalized target value/policy version. Store explicit states or, for this small bot, record only a confirmed Telegram success while accepting that an ambiguous timeout may produce an at-least-once duplicate. Make the check-and-record operation atomic and prevent overlapping runs. Test restart, repeated above-threshold polls, below-then-above re-entry, target changes, failed sends, and two competing runners.

**Warning signs:**
An `@notified` hash exists only in memory; state is keyed solely by ticker; the state write occurs before the send; tests cover two calls in one process but no restart; two bot processes can run simultaneously; there is no documented re-arm rule.

**Phase to address:**
Alert semantics and durable deduplication, after target semantics are defined and before periodic execution is enabled.

---

### Pitfall 2: Retrying Telegram delivery as though it were a harmless read

**What goes wrong:**
A timeout after Telegram accepted `sendMessage` is interpreted as failure and the POST is retried, producing duplicate user-visible alerts. Conversely, retrying permanent failures wastes time and can amplify throttling. Nested retries in `Net::HTTP`, provider code, and the scheduler multiply attempts unexpectedly.

**Why it happens:**
Market quote GETs and notification POSTs are placed under one generic retry wrapper. Developers assume "no response" means "not delivered." Ruby's `Net::HTTP` already has retry behavior for idempotent methods and exposes configurable timeouts, so an added policy can be layered unknowingly. HTTP status alone is also insufficient: transient transport failures, `429`, server errors, authentication errors, invalid chat IDs, and schema failures need different treatment.

**How to avoid:**
Give each integration an explicit retry matrix. Retry BRAPI reads only for bounded transient transport failures, `429`, and selected `5xx` responses, with capped exponential backoff and jitter; honor a provider retry delay when supplied. Do not automatically retry Telegram `sendMessage` after an ambiguous post-send timeout unless an application-level idempotency strategy exists. Never retry authentication, validation, parsing, or programming errors. Centralize the retry count so there is one owner and test the exact number of attempts with an injected sleeper/clock. Configure finite open, read, and write timeouts explicitly.

**Warning signs:**
`rescue StandardError; retry`; identical retry settings for `price_for` and `send_message`; retrying `401`/`403`; sleeps inside unit tests; no maximum elapsed time; attempt counts exceed configuration because more than one layer retries.

**Phase to address:**
Provider error taxonomy, timeouts, and resilience, before scheduling or deduplication.

---

### Pitfall 3: Failure isolation that hides programming defects

**What goes wrong:**
One stock no longer stops the batch, but genuine bugs such as `NoMethodError`, `ArgumentError`, broken invariants, and persistence corruption are swallowed and reported as routine provider failures. The process exits successfully even though no stock was checked, leaving unattended operation silently broken.

**Why it happens:**
Per-stock isolation is implemented with `rescue StandardError` around the whole loop body. The boundary cannot distinguish expected operational failures from configuration errors and programmer defects. Logging an error and continuing feels resilient, but without a result model or exit policy it converts visible failures into hidden ones.

**How to avoid:**
Translate low-level network, HTTP, parsing, and response-schema failures into narrow provider-independent exception types at adapter boundaries. Rescue only those expected operational errors per stock. Validate the complete configuration before starting the run. Let unknown exceptions fail fast after emitting a redacted diagnostic. Return a run summary with checked, alerted, skipped, and failed counts; define nonzero exit behavior for total/systemic failure while allowing partial asset failure to complete.

**Warning signs:**
Broad rescue in `MonitorStocks`; generic "something went wrong" logs; a green exit status with all assets failed; tests expect arbitrary exceptions to be ignored; error messages lack ticker, operation, and error category.

**Phase to address:**
Multi-stock orchestration and typed provider errors; verify again in the observability phase.

---

### Pitfall 4: Floating-point thresholds change decisions at the boundary

**What goes wrong:**
A current price that should equal an absolute or percentage target is classified just above or below it because decimal money was parsed into binary `Float`. Formatting to two decimals can show the target as reached while the underlying comparison says it is not, or vice versa.

**Why it happens:**
`Float` is convenient in YAML and JSON, and simple examples far from the threshold pass. Rounding is added only to display code, leaving domain comparison precision implicit. Percentage targets compound division and multiplication error, and mixed `Float`, integer, and decimal values make equality semantics inconsistent.

**How to avoid:**
Normalize monetary and percentage inputs at the boundary to `BigDecimal` (constructed from decimal strings) or documented integer minor units. Define one rounding/scale policy and decide whether equality reaches the target. Compare normalized domain values; format only at the notification boundary. Add exact-boundary, one-minimum-unit-below/above, decimal-string, and percentage-derived target tests.

**Warning signs:**
Calls to `to_f` in configuration or provider parsing; `round(2)` used to make a failing predicate pass; domain tests only use whole numbers; displayed values disagree with decisions; direct float equality appears in specs.

**Phase to address:**
Target semantics and domain/configuration validation, before deduplication keys persist target values.

---

### Pitfall 5: Ambiguous dual-target semantics create contradictory alerts

**What goes wrong:**
When both percentage and absolute targets exist, the bot may require both, trigger either but send two messages, silently prefer one, or crash when one is absent. A configuration that looks valid produces behavior the user did not intend.

**Why it happens:**
The domain already exposes separate predicates, but the live path supports only percentage targets. Adding `target_price` to YAML without first specifying the policy spreads branching across configuration, use case, message formatting, and deduplication. Truthiness or key order becomes an accidental business rule.

**How to avoid:**
Choose and document one policy before implementation: mutually exclusive target types is simplest; if coexistence is required, define ANY/ALL semantics, alert identity, message content, and re-arm behavior. Represent the policy explicitly in the domain rather than as conditionals in adapters. Reject missing targets, invalid combinations, nonpositive prices, invalid percentages, and duplicate tickers with stock-index/ticker context.

**Warning signs:**
`if target_price ... elsif target_percentage`; behavior depends on YAML key order; both predicates are called but only one alert-state flag exists; no tests cover both-present and neither-present configurations.

**Phase to address:**
Target semantics and configuration validation.

---

### Pitfall 6: Periodic execution overlaps, drifts, or hammers providers

**What goes wrong:**
A slow run is still active when the next interval starts, leading to doubled API calls and duplicate notifications. A `loop { run; sleep(interval) }` drifts because execution time is added to the interval. Fast retries synchronize across assets and intensify a provider outage or rate limit.

**Why it happens:**
Scheduling is treated as a loop rather than an operational policy. There is no single-run lock, no monotonic clock, no shutdown handling, and no maximum run duration. Concurrency is introduced before rate limits and deduplication are safe.

**How to avoid:**
Keep one polling pass independently executable and prefer an external scheduler initially. Enforce single-flight execution with a process/file lock and define whether a missed interval is skipped rather than queued. If an internal scheduler is justified, calculate deadlines from a monotonic clock, handle termination cleanly, and make clock/sleeper injectable. Ensure `timeout budget × stocks + backoff` cannot routinely exceed the interval. Start sequentially; add bounded concurrency or BRAPI batching only from measured need and a documented provider allowance.

**Warning signs:**
Two process IDs touch the same state file; run duration approaches the polling interval; request counts jump after outages; duplicate alerts share nearly identical timestamps; tests require real `sleep`; no lock or overlap test exists.

**Phase to address:**
Periodic execution, only after failure isolation, retry policy, and durable deduplication.

---

### Pitfall 7: Non-atomic or corrupt local state breaks restart behavior

**What goes wrong:**
The process is interrupted while writing deduplication state, leaving truncated JSON/YAML. A subsequent run either crashes, silently resets all alerts and spams the user, or loses the record of confirmed delivery. Two writers overwrite each other.

**Why it happens:**
A database is intentionally out of scope, so a plain file is mistaken for persistence without considering atomic replacement, locking, schema evolution, permissions, and recovery. The happy-path write is tested but power/process interruption is not.

**How to avoid:**
Put persistence behind a small alert-state interface. For a single-host bot, write a complete versioned snapshot to a same-directory temporary file, flush as appropriate, and atomically rename it; combine this with the scheduler's single-run lock. Restrict file permissions, reject malformed state loudly, preserve the corrupt file for diagnosis, and define an explicit reset/migration procedure. Never silently treat unreadable existing state as empty.

**Warning signs:**
Direct `File.write` to the canonical state path; rescue of parse errors returns `{}`; no schema version; state files are world-readable; concurrent-run tests are absent.

**Phase to address:**
Durable deduplication and restart policy.

---

### Pitfall 8: Logs and CI expose credentials through URLs or diagnostics

**What goes wrong:**
The Telegram bot token appears inside a logged request URI, exception, HTTP debug trace, test failure, CI command line, or uploaded log artifact. BRAPI authorization headers or full environment dumps may also leak. Adding observability increases exposure rather than safety.

**Why it happens:**
Telegram embeds the bot token in the URL path, while generic HTTP logging often records full URIs and headers. Developers rely entirely on CI masking, but transformed or URL-encoded secrets are not guaranteed to be redacted. Broad exception inspection and debug modes can bypass carefully written application log messages.

**How to avoid:**
Create structured, allowlisted log fields (ticker, operation, category, attempt, duration) and never log raw request objects, URLs, headers, response bodies, or environment contents. Redact Telegram token path segments before any exception reaches logging. Keep `Net::HTTP#set_debug_output` off in production and CI. Store CI credentials only as individual secrets with least privilege; do not run live-provider tests in normal CI. Add secret scanning and redaction tests using obvious fake canary tokens.

**Warning signs:**
`logger.error(exception.full_message)` around HTTP calls; `response.inspect`; `ENV.inspect`; full Telegram `/bot<TOKEN>/...` URI in snapshots; debug logging enabled in CI; secrets passed as command-line arguments.

**Phase to address:**
Observability and repository/CI foundations, with redaction introduced before richer logging.

---

### Pitfall 9: Infrastructure work expands into an untestable rewrite

**What goes wrong:**
Adding retries and scheduling triggers a framework, background-job system, database, generalized event bus, many provider interfaces, or broad service refactor before the existing behavior is secured. The educational TDD checkpoints disappear, review becomes difficult, and unrelated regressions become hard to localize.

**Why it happens:**
The current services are thin and the entrypoint owns too much, so every improvement exposes nearby design imperfections. Solving all of them at once feels efficient. Tool/library adoption can also precede a concrete operational need.

**How to avoid:**
Deliver vertical, testable phases with explicit non-goals: first preserve the BRAPI spec behavior, then extract `MonitorStocks`, then type errors/timeouts, then define targets/validation, then deduplication, and only then schedule. Prefer standard-library components and one-purpose boundaries. Require a failing behavior test or measured operational need before adding an abstraction or dependency. Keep commits phase-scoped and maintain the full 17-example baseline as it grows.

**Warning signs:**
A phase changes domain, both providers, scheduler, storage, and CI together; production code changes during the test-only refactor; new abstractions have one implementation and no policy; acceptance criteria mention architecture rather than observable behavior.

**Phase to address:**
Every phase through scope gates; enforce first in the initial BRAPI-spec refactor and roadmap planning.

## Technical Debt Patterns

Shortcuts that seem reasonable but create long-term problems.

| Shortcut | Immediate Benefit | Long-term Cost | When Acceptable |
|----------|-------------------|----------------|-----------------|
| `rescue StandardError` per stock | Batch appears resilient | Hides defects and reports false success | Never at the application boundary; only cleanup followed by re-raise |
| One retry wrapper for every provider call | Small amount of code | Duplicate sends, retry storms, permanent-error retries | Never for reads and notification writes together |
| In-memory `notified` set | Quick demo of deduplication | Resets on restart and fails under overlap | Only in a throwaway spike, not periodic operation |
| Direct overwrite of a JSON/YAML state file | No dependency | Corruption and lost updates | Never for canonical state; atomic replace is still simple |
| Keep `Float` and round only for display | Minimal migration | Boundary decisions remain wrong; persisted keys drift | Only while target comparisons remain explicitly experimental |
| Add both targets as nullable fields | Few domain changes | Invalid states and unclear ANY/ALL policy spread | Never without an explicit combination policy |
| Add concurrency immediately | Faster apparent run | Rate-limit pressure, state races, harder diagnostics | Only after sequential metrics prove a need |
| Build scheduler, retries, dedup, and logging in one phase | One release | Large regression surface and lost TDD checkpoints | Never for this learning-oriented project |

## Integration Gotchas

Common mistakes when connecting to external services.

| Integration | Common Mistake | Correct Approach |
|-------------|----------------|------------------|
| BRAPI quote lookup | Treat every non-200, timeout, malformed JSON, missing field, and invalid ticker as the same retryable error | Validate status and schema; translate to typed categories; retry only bounded transient cases |
| BRAPI authentication | Log the request/header while diagnosing failures | Log only operation, ticker, status/category, attempt, and duration; redact headers by construction |
| Telegram `sendMessage` | Retry a timed-out POST and assume no prior delivery | Treat ambiguous delivery separately; record success only from a valid success response and accept/document at-least-once ambiguity |
| Telegram API response | Regard HTTP 200 alone as success | Validate the Bot API JSON envelope and returned success/result shape before recording delivery |
| `Net::HTTP` | Rely on class helpers and defaults while also adding manual retries | Use a configured injected client with explicit open/read/write timeouts and one retry owner |
| YAML configuration | Construct domain objects before validating root/list/key/value types | Parse safely, validate/normalize the entire document with contextual errors, then construct domain values |

## Performance Traps

Patterns that work at small scale but fail as usage grows.

| Trap | Symptoms | Prevention | When It Breaks |
|------|----------|------------|----------------|
| Timeout budget larger than interval | Runs overlap; duplicate calls; lock skips most cycles | Bound per-call attempts and ensure worst-case sequential budget fits the interval | As soon as `assets × attempts × timeout` approaches one interval |
| Immediate retry loops | Provider outage causes request bursts and throttling | Capped exponential backoff with jitter and a total-attempt budget | During the first shared provider outage or `429` response |
| Unbounded thread per ticker | Rate-limit spikes, races in state/logging, hard shutdown | Stay sequential initially; later use measured bounded concurrency/batching | At modest asset counts because the external limit, not CPU, dominates |
| Parsing and writing full state on every small step | Growing latency and corruption window | One atomic update per confirmed event/run; compact, versioned state | When history is stored indefinitely rather than current dedup state |
| Logging full bodies per poll | Large CI/disk logs and possible sensitive data | Structured summaries; debug sampling only with redaction | Under frequent polling even with a small stock list |

## Security Mistakes

Domain-specific security issues beyond general web security.

| Mistake | Risk | Prevention |
|---------|------|------------|
| Logging Telegram request URLs | Bot takeover because the token is part of the path | Allowlist log fields and redact `/bot<token>/`; never log raw URI/request |
| Depending solely on CI automatic masking | Encoded/transformed secrets or debug artifacts remain visible | Register individual secrets, mask derived values, avoid printing them, rotate and delete logs after exposure |
| Passing secrets on the command line | Other processes or audit logs can capture them | Use environment variables or standard input and never echo the environment |
| Accepting arbitrary ticker path text | Authenticated request path/query manipulation | Validate the provider-supported ticker grammar and safely construct URI path segments |
| World-readable alert state/logs | Portfolio/watch-list information leaks locally | Restrictive permissions, minimal retained fields, documented storage path |
| Running live API tests in CI | Secrets exposed to untrusted code and nondeterministic external side effects | Unit/contract tests with fakes; separate explicitly approved smoke checks if ever needed |

## UX Pitfalls

Common user experience mistakes in this domain.

| Pitfall | User Impact | Better Approach |
|---------|-------------|-----------------|
| Alert on every above-target poll | Alert fatigue causes the user to mute the bot | Define crossing/re-arm semantics and persist confirmed alerts |
| Silent partial failure | User assumes unmentioned stocks were checked | Emit a redacted run summary and visible per-stock failure category |
| Ambiguous target message | User cannot tell whether absolute or percentage rule fired | Include ticker, current normalized price, target type/value, and observation time |
| Generic configuration exception | User cannot locate the invalid entry | Report file, stock index/ticker, field, and safe expected form |
| Stale quote presented as current | User makes decisions from old market data | Validate and surface provider timestamp/freshness when available; label observation time clearly |
| No timezone policy | Alert timestamps are confusing across scheduler/host changes | Store UTC and render using one documented timezone |

## "Looks Done But Isn't" Checklist

Things that appear complete but are missing critical pieces.

- [ ] **Multi-stock isolation:** One BRAPI failure does not stop later stocks, but unknown programming exceptions still fail visibly and the run summary/exit status reflects partial or total failure.
- [ ] **Retries:** Attempt count, retryable categories, backoff/jitter, timeout budget, and Telegram ambiguous-delivery behavior are all tested without real sleeping.
- [ ] **Dual targets:** Both-present, neither-present, equality, invalid combination, and alert identity/re-arm behavior are specified and tested.
- [ ] **Periodic execution:** Overlap is prevented, shutdown is handled, interval drift is defined, and worst-case run duration is bounded.
- [ ] **Duplicate prevention:** Repeated polls, restart, failed send, corrupt state, target edit, below-then-above crossing, and concurrent runners are covered.
- [ ] **Validation:** Wrong YAML root/list types, missing keys, duplicate tickers, invalid numeric strings, zero/negative values, malformed YAML, and missing file yield contextual errors.
- [ ] **Observability:** Logs provide ticker/operation/category/attempt/duration and summary counts without URI, headers, bodies, credentials, or raw environment data.
- [ ] **CI:** Runs the full suite on the pinned Ruby version without live credentials, has least-privilege permissions, and includes dependency/secret checks.
- [ ] **Money precision:** Exact threshold and one unit below/above behave consistently between decision, message formatting, and persisted dedup key.
- [ ] **Scope control:** Every phase has explicit non-goals and preserves existing provider/auth/error expectations before adding behavior.

## Recovery Strategies

When pitfalls occur despite prevention, how to recover.

| Pitfall | Recovery Cost | Recovery Steps |
|---------|---------------|----------------|
| Duplicate Telegram alerts | MEDIUM | Stop overlapping/scheduled runs, preserve state/logs, identify event-key/race cause, repair state atomically, add regression test, then resume |
| Alert lost by premature state write | HIGH | Compare confirmed Telegram responses/logs with state, remove only unconfirmed records, resend with explicit operator awareness, change ordering/state model |
| Retry storm/rate limiting | MEDIUM | Disable retries or pause scheduler, honor provider delay, reduce attempt budget, add jitter and category-specific tests |
| Broad rescue hid a bug | MEDIUM | Reproduce from contextual logs, narrow rescue clauses, let unknown error fail, add regression and exit-status test |
| Corrupt state file | MEDIUM | Stop scheduler, retain/quarantine corrupt file, restore last valid snapshot or explicitly reset with duplicate-risk warning, implement atomic versioned writes |
| Credential appears in logs/history | HIGH | Revoke/rotate immediately, delete accessible logs/artifacts where possible, audit usage, add redaction test and secret scan; Git history cleanup requires explicit coordination |
| Float boundary produced wrong alert | MEDIUM | Freeze target edits, migrate normalized values/dedup keys with a version, add boundary tests, communicate possible false positive/negative |
| Scope-expanded rewrite stalls | MEDIUM | Preserve completed tests, split changes by observable behavior, revert only with approval, resume from the smallest phase acceptance criterion |

## Pitfall-to-Phase Mapping

How roadmap phases should address these pitfalls.

| Pitfall | Prevention Phase | Verification |
|---------|------------------|--------------|
| Scope creep during initial cleanup | BRAPI spec-only refactor | Production diff is empty; URL/auth/error expectations and full suite remain green |
| Broad rescue hides defects | Multi-stock orchestration | Expected typed failure continues to next stock; unexpected exception escapes; summary and exit tests pass |
| Unsafe/generic retries | Provider error taxonomy and resilience | Table-driven specs prove category, attempts, delays, timeout and no retry on permanent/programming errors |
| Float boundary errors | Target semantics and validation | Exact and adjacent decimal-boundary specs pass using normalized numeric representation |
| Ambiguous dual targets | Target semantics and validation | Decision table covers one/both/neither target and resulting alert identity |
| Duplicate or lost alerts | Durable deduplication | Repeat/restart/failure/re-arm/target-change/concurrent-run scenarios pass |
| Corrupt local state | Durable deduplication | Interrupted-write/corrupt-file tests preserve prior valid state and fail safely |
| Overlap, drift, provider hammering | Periodic execution | Single-flight and fake-clock tests; worst-case budget documented below interval |
| Credential leakage | Observability and CI foundations | Canary secrets absent from captured logs/test output; no live secrets required in CI; scan passes |
| Silent unattended failure | Observability and CI foundations | Structured per-run summary and stable exit policy tested for success, partial, and total failure |

## Sources

- [Ruby 3.4 `Net::HTTP` documentation](https://ruby-doc.org/3.4/stdlibs/net/Net/HTTP.html) — HIGH confidence: documents explicit open/read/write timeouts and the built-in retry policy for idempotent requests; the initial `max_retries` value is 1.
- [Ruby 3.4 `BigDecimal` documentation](https://ruby-doc.org/3.4/gems/bigdecimal/BigDecimal.html) — HIGH confidence: standard-library decimal arithmetic reference used for the precision recommendation.
- [Telegram Bot API](https://core.telegram.org/bots/api) — HIGH confidence for API envelope and `sendMessage` success contract; it does not provide an exactly-once delivery guarantee.
- [GitHub Actions: Using secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets) — HIGH confidence: recommends masking non-secret sensitive values and avoiding command-line secret passing.
- [GitHub Actions: Secure use reference](https://docs.github.com/en/actions/reference/security/secure-use) — HIGH confidence: automatic redaction is not guaranteed for transformed secrets and exposed credentials should be rotated.
- `.planning/PROJECT.md`, `.planning/codebase/CONCERNS.md`, and `.planning/codebase/TESTING.md` — HIGH confidence for repository constraints, current defects, and test gaps as inspected on 2026-12-17.
- BRAPI-specific retry/rate-limit contract — LOW confidence: no authoritative provider limit was established in this research; the roadmap should avoid hard-coded limits and confirm them during the resilience phase.

---
*Pitfalls research for: Stock Alert Bot*
*Researched: 2026-12-17*
