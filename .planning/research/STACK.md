# Stack Research

**Domain:** Plain-Ruby financial price-alert CLI and unattended scheduled job
**Researched:** 2026-12-17
**Confidence:** HIGH

## Recommended Stack

### Core Technologies

| Technology | Version | Purpose | Why Recommended |
|------------|---------|---------|-----------------|
| CRuby | 3.4.13 | Application runtime | Stay on the project's existing 3.4 line, but move from 3.4.1 to the current security-fixed patch release. Ruby 3.4 remains in normal maintenance, and the November 2026 release addresses security issues that make 3.4.1 unsuitable to pin now. Record `3.4.13` in `.ruby-version` and use `ruby file: ".ruby-version"` in `Gemfile`. |
| Bundler | 2.6.6 | Dependency resolution and reproducible installation | Keep the version already recorded by `Gemfile.lock`; this milestone does not need a Bundler major-version migration. CI can install the lockfile-selected version automatically through `ruby/setup-ruby`. |
| RSpec | 3.13.2 (`~> 3.13`) | Unit, integration, and orchestration tests | Preserve the working test stack and its current lock. Add examples around per-stock isolation, retries, validation, persistence, and run summaries instead of introducing a second test framework. |
| Ruby standard/default libraries | Ruby 3.4.13 set | HTTP, JSON/YAML, logging, locking, temporary files, and scheduling primitives | `Net::HTTP`, `JSON`, `YAML`, `Logger`, `File#flock`, and `Tempfile.create` cover the planned workload without framework overhead. Use configured `Net::HTTP` instances rather than class convenience calls so timeouts and retry ownership are explicit. |

### Supporting Libraries

| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| `bigdecimal` | 4.1.3 (`~> 4.1`) | Exact decimal representation for prices and target comparisons | Add as a runtime dependency when input validation/target semantics are implemented. Convert external numeric strings at the boundary, retain `BigDecimal` through comparison, and format only at presentation time. This removes threshold ambiguity caused by binary `Float`. |
| `logger` + `json` | Ruby 3.4.13 default gems | Structured operational events on stdout/stderr | Use `Logger` with a formatter that emits one JSON object per line. Include event name, run ID, ticker, outcome, duration, and sanitized error category; never include request URLs, headers, response bodies, or tokens. No logging gem is justified at this scale. |
| `tempfile` + `File` | Ruby 3.4.13 standard/default libraries | Crash-resistant local alert-state persistence and overlap protection | For the single-host first implementation, write JSON to a temporary file in the state directory, flush and `fsync` it, close it, then rename it over the target; serialize access with a separate lock file and `File#flock`. Keep this behind an `AlertStateStore` port so a later storage change does not affect use cases. |
| `rubocop` | 1.92.3 (`~> 1.92`, development/test only) | Static style and correctness checks | Introduce with a small explicit configuration and enable new cops deliberately. Add it to CI only after the existing codebase is made clean in a focused phase; do not combine mass autocorrection with behavioral work. |
| `bundler-audit` | 0.9.3 (`~> 0.9`, development/test only) | Audit `Gemfile.lock` and insecure gem sources | Run `bundle exec bundler-audit check --update` in CI. Version 0.9.3 explicitly supports Ruby 3.4 and Bundler 4, so it is compatible with the retained Bundler 2.6 lock. |

### Development and Operations Tools

| Tool | Purpose | Notes |
|------|---------|-------|
| GitHub Actions | CI on pushes and pull requests | Use `actions/checkout@v6` and `ruby/setup-ruby@v1` with `bundler-cache: true`, then run RSpec, RuboCop, and bundler-audit as separate named steps/jobs. Prefer SHA-pinning third-party actions in the actual workflow and update pins intentionally. |
| OS scheduler + process supervisor | Periodic production execution | Keep the bot a one-shot command and schedule it with `cron`/`systemd` timer on Linux or `launchd` on macOS. This makes interval, restart, environment, logs, and exit status operational concerns while keeping domain/application code deterministic. Prevent overlapping runs with the same file-lock mechanism used by the local state store. |
| GitHub Actions `schedule` | Low-cost prototype scheduling only | It is acceptable only if delayed/dropped runs are tolerable and alert state lives in durable external storage. GitHub documents that scheduled runs can be delayed or dropped under load; the runner filesystem is not a suitable persistence mechanism for duplicate suppression. |

## Installation

Pin the runtime first:

```text
# .ruby-version
3.4.13
```

Declare only the dependencies justified above:

```ruby
# Gemfile
source "https://rubygems.org"

ruby file: ".ruby-version"

gem "bigdecimal", "~> 4.1"

group :development, :test do
  gem "bundler-audit", "~> 0.9", require: false
  gem "rspec", "~> 3.13"
  gem "rubocop", "~> 1.92", require: false
end
```

Then resolve through Bundler and commit the resulting lockfile only after explicit approval:

```bash
bundle install
bundle exec rspec
bundle exec rubocop
bundle exec bundler-audit check --update
```

`Logger`, `JSON`, `YAML`, `Net::HTTP`, `File`, and `Tempfile` require no additional Gemfile entries while Ruby 3.4.13 is pinned.

## Implementation-Aware Recommendations

### Multi-stock orchestration and failure isolation

- Keep synchronous, sequential iteration for the initial `MonitorStocks` use case. It is predictable, easy to test, and naturally respects a small provider quota.
- Return or record a typed result per ticker (`checked`, `notified`, `skipped`, `failed`) and emit one sanitized log event for each, followed by a run summary.
- Inject the one-stock checker, logger, clock, and state store. Keep `bin/bot` responsible only for validation of process configuration, object construction, and exit status.
- Do not add threads or an async framework until measured run duration or provider batching makes sequential execution inadequate.

### Operational resilience

- Replace `Net::HTTP.get_response`/`post_form` convenience calls with a small injected transport object using explicit `open_timeout`, `read_timeout`, and `write_timeout` values.
- Set a finite retry budget and retry only transient transport failures plus explicitly selected `408`, `429`, and `5xx` responses. Honor `Retry-After` when supplied; otherwise use capped exponential backoff with jitter.
- Keep retry policy outside provider response parsing, inject `sleep`/clock behavior for deterministic specs, and never retry validation errors, authentication failures, malformed success payloads, or Telegram application rejections blindly.
- Preserve one error vocabulary per port. Provider-specific HTTP, JSON, schema, DNS/TLS, timeout, and quota details should become typed market-data or notification failures before reaching `MonitorStocks`.

### Duplicate-alert prevention

- Start with a repository-independent local JSON state file in a configurable durable directory, not inside the source tree. Store a schema version plus a stable target fingerprint, notification status, and timestamp per ticker/target policy.
- Define the notification boundary as idempotent: check state, attempt delivery, and mark notified only after Telegram confirms success. A failed delivery must remain eligible for a later retry.
- Protect the whole read/decide/write operation with `File#flock`, and replace state through same-directory `Tempfile.create` + `File.rename` to avoid partial JSON after a crash.
- Move to SQLite or another durable store only when multiple hosts/processes must coordinate, history/querying becomes a requirement, or the state no longer fits a small local file.

### Validation and observability

- Implement explicit Ruby validation objects/errors; do not add a schema/validation gem for one small YAML document. Validate root type, allowed/required keys, duplicate tickers, ticker format, positive decimals, target exclusivity/coexistence policy, and unknown keys before constructing domain objects.
- Produce newline-delimited JSON logs to stdout/stderr so process supervisors can collect them. Log stable event fields rather than free-form exception dumps.
- Exit `0` only when the run completed according to the agreed partial-failure policy; use stable non-zero codes for startup/configuration failure and complete operational failure. A per-stock failure may still permit later stocks to run and should appear in the final summary.

## Alternatives Considered

| Recommended | Alternative | When to Use Alternative |
|-------------|-------------|-------------------------|
| Standard-library `Net::HTTP` wrapper | Faraday | Use Faraday only after a concrete need for middleware composition, multiple HTTP backends, or substantially more integrations outweighs another runtime dependency. |
| Local atomic JSON state + `flock` | SQLite | Use SQLite when concurrent processes, larger state, indexed queries, migrations, or durable event history become real requirements. |
| OS scheduler running a one-shot command | In-process `loop { sleep interval }` | Use an in-process loop only on a platform without a scheduler/supervisor and after defining signal handling, config reload, overlap, drift, and crash recovery. |
| Custom small validators | `dry-validation` | Use a validation framework only if configuration becomes nested/conditional enough that explicit Ruby validators are harder to understand and maintain. |
| `Logger` + JSON formatter | Semantic Logger / OpenTelemetry | Add richer telemetry only when logs feed an established observability backend or cross-service traces/metrics are required. |
| Sequential monitoring | Threads/async jobs | Add bounded concurrency only after measurements show sequential calls miss the required monitoring window and BRAPI quotas/batching rules are understood. |

## What NOT to Use

| Avoid | Why | Use Instead |
|-------|-----|-------------|
| Rails, Active Job, Sidekiq, or a job-queue platform | They introduce web/framework, Redis, worker, deployment, and lifecycle complexity for one small scheduled command. | Plain Ruby use cases plus an OS scheduler. |
| `whenever` for scheduling | It generates cron configuration through another gem without solving supervision, locking, persistence, or observability. | Commit/document the native scheduler unit or crontab entry for the deployment target. |
| Automatic `Net::HTTP` retries plus an additional outer retry loop | Layered retries multiply attempts and can duplicate Telegram delivery or exceed provider limits. | One explicit retry owner with a tested attempt budget; configure transport retries consistently. |
| Raw `Float` for target decisions | Binary representation can make exact threshold behavior surprising. | `BigDecimal` from validated decimal input. |
| GitHub Actions artifact/cache as alert state | Caches/artifacts are not transactional mutable application storage and scheduled runners are ephemeral. | A durable local volume/state directory or, when required, a real shared store. |
| Logging full exceptions, HTTP requests, URLs, headers, or response bodies | Telegram tokens occur in URL paths and external payloads may leak credentials or sensitive context. | Sanitized typed error categories and allowlisted structured fields. |

## Stack Patterns by Variant

**If the bot runs on one persistent host:**
- Use one-shot execution, native scheduling, a durable local state directory, `flock`, atomic JSON replacement, and stdout JSON logs.
- This is the recommended first production shape because it satisfies periodic execution and duplicate suppression with no database or worker framework.

**If the bot runs on ephemeral CI runners:**
- Use GitHub Actions only as a prototype scheduler and put alert state in genuinely durable external storage.
- Accept that schedule timing is best-effort, use workflow concurrency controls, and never assume the workspace persists between runs.

**If multiple hosts must monitor the same targets:**
- Replace file persistence/locking with a transactional shared store and enforce an idempotency key at the notification boundary.
- Do not attempt distributed coordination with network-mounted JSON files.

## Version Compatibility

| Package A | Compatible With | Notes |
|-----------|-----------------|-------|
| Ruby 3.4.13 | Existing Ruby 3.4 code | Patch-line upgrade preserves the language target while applying current fixes. Verify the full suite before changing `.ruby-version` and `Gemfile.lock`. |
| Bundler 2.6.6 | Ruby 3.4.13 and current `Gemfile.lock` | `ruby/setup-ruby` reads `BUNDLED WITH` and installs the selected Bundler automatically. No Bundler 4 migration is needed for this milestone. |
| RSpec 3.13.2 | Ruby 3.4.13 | Already proven by the project on Ruby 3.4.1; rerun all examples after the patch runtime upgrade. |
| BigDecimal 4.1.3 | Ruby >= 2.6; recommended Ruby 3.4.13 | Add explicitly so monetary semantics and dependency resolution are visible rather than relying on whichever default-gem revision happens to be installed. |
| RuboCop 1.92.3 | Ruby >= 2.7; recommended Ruby 3.4.13 | Pin the minor line and review new cops/config changes during controlled updates. |
| bundler-audit 0.9.3 | Ruby 3.4, Bundler 2.6.6 | Release notes explicitly add Ruby 3.4 and Bundler 4 support; older Bundler remains supported. |
| `actions/checkout@v6` + `ruby/setup-ruby@v1` | GitHub-hosted Ubuntu runner, Ruby 3.4 | `bundler-cache: true` performs install/cache using the lockfile. Pin third-party action revisions by commit SHA in the final workflow. |

## Sources

- [Ruby maintenance branches](https://www.ruby-lang.org/en/downloads/branches/) — Ruby 3.4 remains under normal maintenance (HIGH).
- [Ruby releases](https://www.ruby-lang.org/en/downloads/releases/) and [Ruby security news](https://www.ruby-lang.org/en/news/) — current 3.4.13 patch and security-upgrade rationale (HIGH).
- [Bundler Ruby directive](https://bundler.io/guides/gemfile_ruby.html) — deriving the runtime requirement from `.ruby-version` (HIGH).
- [Ruby 3.4 `Net::HTTP`](https://ruby-doc.org/3.4/stdlibs/net/Net/HTTP.html) — configured sessions, timeouts, and retry-related attributes (HIGH).
- [Ruby 3.4 `Logger`](https://ruby-doc.org/3.4/stdlibs/logger/Logger.html) — severity, timestamp, output, rotation, and formatter support (HIGH).
- [Ruby 3.4 `File`](https://docs.ruby-lang.org/en/3.4/File.html) and [`Tempfile`](https://ruby-doc.org/3.4/stdlibs/tempfile/Tempfile.html) — file locking, rename, and recommended temporary-file creation (HIGH).
- [Ruby 3.4 `JSON`](https://docs.ruby-lang.org/en/3.4/JSON.html) and [`BigDecimal` versions](https://rubygems.org/gems/bigdecimal/versions) — serialization and arbitrary-precision decimal arithmetic; RubyGems lists 4.1.3 as current (HIGH).
- [GitHub: Building and testing Ruby](https://docs.github.com/en/actions/tutorials/build-and-test-code/ruby) and [`ruby/setup-ruby`](https://github.com/ruby/setup-ruby/blob/master/README.md) — Bundler selection, caching, and supported Ruby setup (HIGH).
- [GitHub Actions scheduled-workflow troubleshooting](https://docs.github.com/en/actions/how-tos/troubleshoot-workflows) and [concurrency](https://docs.github.com/en/actions/concepts/workflows-and-actions/concurrency) — delays/drops and overlap controls (HIGH).
- [RuboCop on RubyGems](https://rubygems.org/gems/rubocop) — role, current version series, and Ruby requirement (HIGH).
- [`bundler-audit` releases](https://github.com/rubysec/bundler-audit/releases) and [RubyGems versions](https://rubygems.org/gems/bundler-audit/versions) — version 0.9.3 and Ruby 3.4/Bundler 4 support (HIGH).

---
*Stack research for: Stock Alert Bot*
*Researched: 2026-12-17*
