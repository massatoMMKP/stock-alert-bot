---
phase: 02
slug: target-semantics-and-input-validation
status: verified
threats_open: 0
asvs_level: 1
created: 2026-12-28
---

# Phase 02 — Security

> Per-phase security contract: threat register, accepted risks, and audit trail.

---

## Trust Boundaries

| Boundary | Description | Data Crossing |
|----------|-------------|---------------|
| Market data → domain | Provider observations enter target evaluation | Untrusted numeric price |
| YAML → configuration | Local serialized input is converted into domain objects | Untrusted ticker and target values |
| Configuration → executable | Valid stocks and contextual entry errors enter the composition root | Validated domain objects and local error text |
| Environment → providers | Credentials are read only after configuration succeeds | BRAPI and Telegram secrets |
| Executable → stderr | Expected configuration failures are presented to the operator | Credential-free local diagnostics |

---

## Threat Register

| Threat ID | Category | Component | Disposition | Mitigation | Status |
|-----------|----------|-----------|-------------|------------|--------|
| T-02-01 | Tampering | Target numeric inputs | mitigate | `Stock` accepts finite numerics, converts through decimal strings, enforces one target shape, and compares explicitly rounded `BigDecimal` values; boundary specs pass. | closed |
| T-02-02 | Denial of Service | Domain construction/comparison | mitigate | Unsupported, incomplete, and nonfinite values fail fast with `ArgumentError`; the domain performs no external I/O or unbounded iteration. | closed |
| T-02-03 | Information Disclosure | Domain errors | accept | Domain errors identify only invalid field/shape semantics and contain no credentials, requests, or provider responses. | closed |
| T-02-04 | Tampering | YAML deserialization | mitigate | `YAML.safe_load_file` runs with aliases disabled and no permitted application classes; document structure is explicitly validated; malicious-shape specs pass. | closed |
| T-02-05 | Tampering | Numeric/ticker fields | mitigate | Exact scalar types, finiteness, positivity, normalized ticker syntax, exclusive target shapes, and `BigDecimal` conversion are enforced before `Stock` construction. | closed |
| T-02-06 | Repudiation | Duplicate/error reporting | mitigate | YAML order is preserved and errors include path, one-based item, normalized ticker when available, field, reason, and original valid duplicate index. | closed |
| T-02-07 | Information Disclosure | Validation messages | mitigate | Entry errors contain only local path/item/ticker/field/reason context; provider objects and environment values are unavailable to `StockConfig`. | closed |
| T-02-08 | Denial of Service | Malformed configuration | mitigate | Malformed or structurally unusable YAML and zero-valid-stock input fail once with `ConfigurationError`; processing is bounded by the finite list. | closed |
| T-02-09 | Tampering | Executable ordering | mitigate | `StockConfig#load` completes and all entry errors are emitted before provider construction and valid-stock iteration; interaction-order specs pass. | closed |
| T-02-10 | Information Disclosure | stderr/configuration failures | mitigate | Only clean configuration messages reach stderr; tests use synthetic credentials and assert exact fatal output without a stack trace. | closed |
| T-02-11 | Denial of Service | Expected fatal configuration | mitigate | Expected fatal input returns nonzero before credential lookup or provider construction and is not retried. | closed |
| T-02-12 | Repudiation | Partial entry rejection | mitigate | Every ordered entry error is emitted before retained valid stocks are processed, making all rejected entries observable. | closed |
| T-02-13 | Elevation of Privilege | Exception handling | mitigate | The executable rescues only `StockConfig::ConfigurationError`; unexpected programming errors propagate and remain diagnosable. | closed |
| T-02-SC | Tampering | Package supply chain | accept | The approved explicit `bigdecimal` dependency is narrowly justified for Ruby 3.4 compatibility and pinned to 4.1.2 in `Gemfile.lock`; no other runtime dependency was added. | closed |

*Status: open · closed*
*Disposition: mitigate (implementation required) · accept (documented risk) · transfer (third-party)*

---

## Accepted Risks Log

| Risk ID | Threat Ref | Rationale | Accepted By | Date |
|---------|------------|-----------|-------------|------|
| AR-02-01 | T-02-03 | Field/shape names in domain exceptions are necessary diagnostics and disclose no secret or provider data. | Project owner via approved Phase 2 scope | 2026-12-20 |
| AR-02-02 | T-02-SC | Ruby 3.4 requires the default-gem dependency to be declared for Bundler; the owner explicitly approved adding it and the lockfile pins the resolved version. | Project owner | 2026-12-20 |

---

## Security Audit Trail

| Audit Date | Threats Total | Closed | Open | Run By |
|------------|---------------|--------|------|--------|
| 2026-12-28 | 14 | 14 | 0 | Codex inline audit |

### Evidence Reviewed

- All three Phase 2 plan threat models and their implementation artifacts.
- `02-REVIEW.md`: clean, zero findings.
- `02-VERIFICATION.md`: passed, 7/7 must-haves verified.
- Complete offline suite: 55 examples, 0 failures.
- Focused Phase 2 suite: 45 examples, 0 failures.
- Phase 1 regression: 4 examples, 0 failures.
- `git diff --check`: clean; schema drift: none; codebase drift: no action required.

---

## Sign-Off

- [x] All threats have a disposition (mitigate / accept / transfer)
- [x] Accepted risks documented in Accepted Risks Log
- [x] `threats_open: 0` confirmed
- [x] `status: verified` set in frontmatter

**Approval:** verified 2026-12-28
