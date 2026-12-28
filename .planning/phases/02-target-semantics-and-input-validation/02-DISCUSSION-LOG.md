# Phase 2: Target Semantics and Input Validation - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-20
**Phase:** 02-target-semantics-and-input-validation
**Areas discussed:** YAML target format, ticker normalization and duplicates, validation error reporting, decimal precision and rounding

---

## YAML Target Format

| Decision | Options considered | Selected |
|----------|--------------------|----------|
| YAML scalar types | Strict numeric values; coerce numeric strings | Strict numeric values |
| Valid numeric range | Positive only; allow zero percentage; allow negative targets | Positive only |
| Absolute-target fields | `target_price` only; accept and ignore `purchase_price`; retain unused purchase information | `target_price` only |
| Percentage range | Any positive percentage; maximum 100%; integers only | Any positive percentage |

**User's choice:** Ticker is a string; configured monetary and percentage values are numeric, positive, and non-zero. Percentage targets use `purchase_price` plus `target_percentage`; absolute targets use only `target_price`. Fractional percentages and percentages above 100 are valid.

**Notes:** Monitoring price decreases was explicitly deferred until the initial project is complete.

---

## Ticker Normalization and Duplicates

| Decision | Options considered | Selected |
|----------|--------------------|----------|
| Normalization | Remove whitespace and uppercase; preserve input | Remove whitespace and uppercase |
| Syntax | Four letters plus one or two digits; flexible alphanumeric; local allowlist | Four letters plus one or two digits |
| Duplicate resolution | First valid occurrence; reject all occurrences; last occurrence | First valid occurrence |

**User's choice:** Normalize before validating and detecting duplicates. Accept the general B3 form of four letters followed by one or two digits. Continue monitoring the first valid occurrence and reject later duplicate entries.

**Notes:** The user identified that order-dependent selection is imperfect but preferred keeping the first valid target active over disabling it. Persistent unique-ticker storage and explicit update behavior were deferred.

---

## Validation Error Reporting

| Decision | Options considered | Selected |
|----------|--------------------|----------|
| Invalid stock entry | Stop the whole run; skip invalid entries and continue valid ones | Skip invalid entries and continue valid ones |
| Error context | File/item/ticker/field/reason; field/reason only; raw exception | File/item/ticker/field/reason |
| Message language | Portuguese; English; English code with Portuguese explanation | English |
| Stack traces | Clean expected errors and full unexpected errors; always; never | Clean expected errors and full unexpected errors |

**User's choice:** An invalid stock must not prevent other valid stocks from being monitored. Validation scans the list before external calls, reports contextual English errors to `stderr`, and continues with valid entries. Structural file failures and configurations with no valid stocks remain fatal.

**Notes:** The discussion initially assumed fail-fast validation for the entire configuration. The user rejected that behavior because one bad entry must not suspend existing valid monitoring. Expected configuration errors remain concise; unexpected defects retain stack traces. Operational logging and partial-success exit semantics were deferred to Phase 5.

---

## Decimal Precision and Rounding

| Decision | Options considered | Selected |
|----------|--------------------|----------|
| Monetary precision | Round to cents; reject extra precision; retain all decimal places | Round to cents |
| Tie-breaking | Half-up; half-even; truncate | Half-up |
| Observed-price normalization | Normalize target and observed price; target only; display only | Normalize target and observed price |
| Percentage precision | Preserve full configured precision; round percentage first; limit to two places | Preserve full configured precision |

**User's choice:** Use `BigDecimal`, preserve percentage precision, normalize monetary values to two decimal places with half-up rounding, and treat equality as reached.

**Notes:** The user initially selected truncation, then changed to half-up after reviewing how truncation could trigger an alert before the exact mathematical target.

---

## the agent's Discretion

- Internal validation/result structures and exception class names.
- Exact conversion mechanism from accepted YAML numeric scalars to `BigDecimal`.
- Exact English message wording within the required contextual format.
- Internal unification of percentage and absolute target evaluation.

## Deferred Ideas

- Alerts for price decreases.
- VM-hosted configuration updates without full application deployment.
- Google Cloud free-tier deployment, budgeting, scheduling, and recovery.
- Persistent unique-ticker storage with explicit target updates, potentially backed by a database.
- Credential-safe operational logging and a diagnostic mode.
- Partial-success process exit semantics.
