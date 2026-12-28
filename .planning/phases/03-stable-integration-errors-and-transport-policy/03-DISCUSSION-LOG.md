# Phase 3: Stable Integration Errors and Transport Policy - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-28
**Phase:** 3-stable-integration-errors-and-transport-policy
**Areas discussed:** Provider-independent errors, BRAPI plan and retries, transport timeouts, Telegram delivery ambiguity

---

## Provider-Independent Errors

| Option | Description | Selected |
|--------|-------------|----------|
| Base plus semantic subclasses | One shared base with transport, timeout, HTTP, invalid-response, and not-found/rejected categories | ✓ |
| Single message-only error | One exception class distinguished by message text | |
| Provider-specific exceptions | Let BRAPI and Telegram types escape upward | |

**User's choice:** Accepted the recommendation for a small base-plus-subclasses hierarchy.
**Notes:** The contract must remain provider-independent, support general or specific rescue, and avoid parsing messages or creating a class per HTTP status.

---

## BRAPI Plan and Quote Retries

| Option | Description | Selected |
|--------|-------------|----------|
| Gratuito with one safe retry | Remain on Gratuito; at most two total attempts for a narrow transient set | ✓ |
| No quote retry | Fail every quote after its first attempt | |
| Multiple retries | Spend more quota for additional transient recovery | |

**User's choice:** The project is on BRAPI Gratuito and will remain there; accepted the recommended one-retry policy.
**Notes:** Retry transport/timeout, 429 with bounded `Retry-After`, and 500/502/503/504 only. Never retry deterministic client, ticker, or response-shape failures.

---

## Transport Timeouts

| Option | Description | Selected |
|--------|-------------|----------|
| 5s connect/write, 10s read | Cross-region tolerance with a finite CLI runtime | ✓ |
| Aggressive 2s/5s | Faster failure with more false timeouts | |
| Lenient 10s/30s | More tolerance but excessive sequential blocking | |

**User's choice:** Accepted the recommended 5-second connection/write and 10-second read limits.
**Notes:** Values must be explicit and injectable, with no global `Net::HTTP` mutation.

---

## Telegram Delivery Ambiguity

| Option | Description | Selected |
|--------|-------------|----------|
| Retry only proven pre-delivery rejection | Retry only a structured rejection with usable `retry_after`; never retry ambiguity | ✓ |
| Never retry Telegram | Treat every failure as final for the current run | |
| Retry transient failures generally | Retry timeouts, disconnects, and server failures despite duplicate risk | |

**User's choice:** Retry only when the response proves the message was rejected before delivery.
**Notes:** Ambiguous transport outcomes, malformed responses, and timeouts are never retried. A valid structured rate-limit rejection may be retried once within the bounded wait policy.

---

## the agent's Discretion

- Exact error names and namespace layout.
- Single retry-policy placement within existing boundaries.
- Credential-safe English error wording.
- Exact short bounded backoff compatible with the approved timeout budget.

## Deferred Ideas

- Multi-stock isolation, operational outcomes, scheduling, batching, alternate providers, and persistence remain assigned to later roadmap phases.
