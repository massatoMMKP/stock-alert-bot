# Phase 3: Implementation Patterns

**Mapped:** 2026-12-28

## Closest Existing Analogs

| New responsibility | Existing analog | Preserve | Change deliberately |
|--------------------|-----------------|----------|---------------------|
| Shared HTTP transport | Injected `http_client` in both providers | Constructor injection and offline doubles | Replace convenience class methods with `get` / `post_form` on a configured instance transport. |
| Market error contract | `market_data_errors.rb` | One base error and semantic subclasses | Expand to transport, timeout, HTTP, invalid response, and unknown ticker; attach status/delay data. |
| Notification error contract | `TelegramProvider::APIError` | Adapter translates external failures | Move stable errors outside the concrete provider and keep provider names out of callers. |
| Quote retry | `MarketDataService#price_for` pass-through | Application-facing provider boundary | Make this the only quote retry owner with injected sleeper. |
| Telegram retry | `NotificationService#notify` pass-through | Formatting plus delivery delegation | Retry only structured confirmed rejection; never catch ambiguous failures. |
| TDD structure | Phase 2 plans and current provider specs | Named subjects, inline doubles, exact behavior contexts | Add explicit attempt-count, delay, timeout, and leakage assertions. |

## File Mapping

| Planned file | Closest source/spec | Notes |
|--------------|---------------------|-------|
| `lib/infrastructure/http/net_http_client.rb` | Both current provider HTTP calls | Small shared mechanism only; no provider semantics or retry policy. |
| `spec/infrastructure/http/net_http_client_spec.rb` | Provider request expectations | Inject an HTTP class/connection double and assert settings/request objects. |
| `market_data_errors.rb` | Existing same file | Preserve `MarketDataError` base while replacing ambiguous subclasses with complete semantic contract. |
| `notification_errors.rb` | `TelegramProvider::APIError` | New provider-independent boundary file. |
| `brapi_provider.rb` and spec | Existing same pair | Keep endpoint/auth behavior; add safe translation and response-shape validation. |
| `market_data_service.rb` and spec | Existing same pair | Single bounded GET retry owner. |
| `telegram_provider.rb` and spec | Existing same pair | Keep endpoint/form payload; recognize structured pre-delivery rejection only. |
| `notification_service.rb` and spec | Existing same pair | Preserve message format; add one safe retry path. |

## Conventions to Preserve

- Explicit `require_relative`; no autoloader or new gem.
- Keyword constructor injection and two-space indentation.
- Provider specs use fake credentials and transport doubles only.
- Production classes do not log; errors use fixed English wording.
- Unexpected programming errors are not rescued.
- RED, GREEN, and REFACTOR results are recorded per plan.

## Scope Guardrails

- Do not add monitor orchestration, per-stock rescue, logging, exit codes, persistence, scheduling, batching, or concurrency.
- Do not change the domain or `CheckStockTarget` interfaces.
- Do not introduce a generic retry framework or provider registry.
- Do not commit without explicit user approval.
