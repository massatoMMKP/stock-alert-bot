# Phase 4: Multi-Stock Orchestration - Discussion Log

> Audit trail only. Planning and implementation decisions are in `04-CONTEXT.md`.

**Date:** 2026-12-28
**Phase:** 4 - Multi-Stock Orchestration
**Areas discussed:** Already-alerted outcome, failure detail, unexpected-error presentation

## Already-Alerted Outcome

| Option | Description | Selected |
|--------|-------------|----------|
| Logs as suppression state | Read log history to decide if an alert was already sent. | |
| Injectable decision, durable state later | Represent and test suppression in Phase 4, but defer real cross-run state to Phase 6. | ✓ |
| Omit the outcome | Add the outcome only when persistence arrives. | |

**User's choice:** Approved the recommendation for an injectable decision boundary and no log-based suppression.
**Notes:** The user asked whether this belonged in the log. Logs remain diagnostic only.

## Failure Detail

| Option | Description | Selected |
|--------|-------------|----------|
| Category only | Show only quote or delivery failure. | |
| Category and safe reason | Show ticker, category, and normalized credential-safe reason. | ✓ |
| Raw provider response | Include full request or response details. | |

**User's choice:** Approved category and safe reason.
**Notes:** Existing normalized errors provide safe wording; raw provider content must never be shown.

## Unexpected Errors

| Option | Description | Selected |
|--------|-------------|----------|
| Continue and summarize | Convert unexpected errors into routine failures. | |
| Stop with no final summary | Keep earlier lines visible, surface the exception, and do not claim a completed run. | ✓ |
| Stop with partial summary | Print a partial summary before propagating the exception. | |

**User's choice:** Approved stopping without a final summary.
**Notes:** Unexpected errors retain their stack trace and halt later checks.

## The Agent's Discretion

- Exact result object names, safe English wording, and checked-count definition within the agreed behavior.

## Deferred Ideas

- Timestamped logging and exit semantics: Phase 5.
- Durable alert state and real cross-run suppression: Phase 6.
