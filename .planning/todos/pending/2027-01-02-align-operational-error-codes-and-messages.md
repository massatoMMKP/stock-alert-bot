---
created: 2027-01-02T00:55:00Z
title: Align operational error codes and safe messages
area: general
files:
  - lib/application/operational_errors.rb
  - spec/use_cases/monitor_stocks_spec.rb
---

## Problem

Operational error codes and safe messages are maintained in separate mappings. The existing tests cover known errors but a newly introduced error can be added to only one mapping and silently fall back to a generic diagnosis. Review comment in PR #14 identified this as a non-blocking maintenance issue.

## Solution

After Phase 5, assess a single cohesive definition of codes and safe messages or a focused completeness check. Preserve safe generic fallbacks for unrecognized subclasses, provider-independent contracts and the special handling of numeric HTTP status values. Avoid unnecessary abstractions and use offline RED/GREEN/REFACTOR tests.
