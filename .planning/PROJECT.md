# Stock Alert Bot

## What This Is

Stock Alert Bot is a personal, open-source command-line application written in plain Ruby. It reads a YAML list of financial assets, obtains current prices from BRAPI, evaluates configured targets, and sends alerts through Telegram.

The project is also a practical software-engineering learning environment. Development prioritizes clear architecture, automated tests, incremental delivery, maintainability, resilience, and understanding the reasoning behind each change.

## Core Value

Reliably notify the user when a configured asset target is reached, without coupling business rules to external providers.

## Requirements

### Validated

- ✓ Load multiple monitored assets from YAML configuration — existing
- ✓ Represent stocks and calculate percentage appreciation in the domain layer — existing
- ✓ Evaluate percentage targets and isolated absolute-price targets in the domain — existing
- ✓ Coordinate one stock check through `CheckStockTarget` using injected collaborators — existing
- ✓ Obtain market prices through the `MarketDataService`/`MarketDataProvider` boundary and BRAPI adapter — existing
- ✓ Send formatted alerts through the `NotificationService`/`NotificationProvider` boundary and Telegram adapter — existing
- ✓ Keep credentials outside source control and read them from environment variables — existing runtime behavior
- ✓ Run the current automated suite with 17 examples and no failures — verified before GSD initialization
- ✓ Keep the `BrapiProvider` specification free of duplicated default HTTP response setup while preserving request and error behavior — validated in Phase 1: BRAPI Spec Baseline
- ✓ Configure exactly one percentage or absolute-price target per stock and evaluate both through one deterministic `BigDecimal` policy — validated in Phase 2: Target Semantics and Input Validation
- ✓ Validate the complete YAML watchlist with contextual errors before credentials, providers, or external requests are reached — validated in Phase 2: Target Semantics and Input Validation
- ✓ Normalize market-data and notification failures behind safe provider-independent errors with bounded retry/timeout policy — validated in Phase 3: Stable Integration Errors and Transport Policy
- ✓ Run the watchlist through a testable sequential `MonitorStocks` workflow with explicit outcomes and reconciled totals — validated in Phase 4: Multi-Stock Orchestration
- ✓ Continue after known per-stock quote or delivery failures while leaving unexpected errors visible — validated in Phase 4: Multi-Stock Orchestration

### Active

- [ ] Run monitoring periodically at a configurable interval while respecting provider limits
- [ ] Prevent repeated notifications for a target already reported, including a defined restart policy
- [ ] Add sufficient observability for unattended operation without exposing credentials
- [ ] Establish repository delivery basics: ignore policy, setup documentation, CI, security checks, license, and first release guidance

### Out of Scope

- Automatic stock purchases, sales, brokerage access, or any financial transaction — the application only monitors and notifies
- Rails or another application framework — plain Ruby is an explicit learning and simplicity constraint
- A database in the initial implementation — persistence should be introduced only after the duplicate-alert policy requires it
- Additional notification or market-data providers without a concrete requirement — avoid speculative integrations
- Large architectural rewrites or abstractions without demonstrated need — preserve KISS and YAGNI

## Context

- The repository is a brownfield Ruby 3.4.1 project using RSpec 3.13.2, Bundler 2.6.6, and standard-library `Net::HTTP`, `JSON`, and `YAML`.
- `bin/bot` is the composition root and delegates one synchronous watchlist pass to `MonitorStocks` before exiting.
- The architecture separates domain, use-case, and infrastructure concerns and uses dependency injection plus provider contracts for external services.
- Provider-independent operational errors and their credential-safe presentation policy live in `lib/application/operational_errors.rb`; adapters raise them and `MonitorStocks` handles only their two error roots.
- BRAPI and Telegram integrations are operational and covered by unit tests with injected HTTP doubles.
- Percentage and absolute-price targets now share one domain predicate and one live use-case path, with explicit two-decimal half-up semantics.
- YAML configuration is fully validated before credentials or provider construction; valid entries may proceed alongside ordered contextual entry errors.
- Known BRAPI and Telegram failures are normalized and isolated per stock; unexpected defects still stop the run, and no final summary is printed after such an abort.
- The application has no persisted notification state, scheduling, structured logging, CI configuration, tracked README, tracked `.gitignore`, or pinned Ruby version.
- GSD replaces Linear as the source of truth for project planning. Work is represented by requirements, roadmap phases, phase plans, state, and verification artifacts under `.planning/`.
- Phases 1 through 4 are complete; the next active phase defines operational logging, exit semantics, and repository delivery foundations.

## Constraints

- **Technology**: Use plain Ruby and prefer the standard library — frameworks and dependencies require a concrete technical justification and prior approval.
- **Architecture**: Domain rules must not depend on BRAPI, Telegram, HTTP, YAML, or provider implementations — external details remain behind injected boundaries.
- **Development method**: Use incremental TDD/BDD with explicit RED, GREEN, and REFACTOR checkpoints — do not implement several stages at once.
- **Scope**: Work only within the active GSD phase or plan — unrelated functionality requires discussion before inclusion.
- **Collaboration**: Explain the problem, trade-offs, expected behavior, changed files, and real command results — the project is educational as well as functional.
- **Approval**: Authorization to implement a phase or task includes creating its branch, making atomic commits, pushing that branch, and opening its pull request; merging, material architectural changes, and unrelated external mutations still require separate explicit authorization.
- **Git delivery**: Before starting any task or creating its branch, switch to `main` and run `git pull --ff-only origin main`; proceed only after the pull succeeds, then create a task-specific branch from that updated `main`. Commit each completed GREEN/REFACTOR increment with an English Conventional Commit message, then push and open a pull request after verification — never implement directly on `main` or branch from stale/previous-task work.
- **Security**: Never store or expose BRAPI or Telegram credentials in code, planning artifacts, logs, tests, or Git history.
- **Testing**: Unit tests must not call real external APIs; behavior changes require tests and the complete suite must pass before a change is considered ready. Before opening a pull request, explicitly report required manual tests and wait for their result, or explicitly state that no manual test is required.
- **CI visibility**: When creating or modifying CI, use separately named jobs/checks for each distinct responsibility (for example tests, architecture, lint/metrics, and dependency auditing), so each result and failure is visible on the pull request without opening a combined job log. Keep required branch-protection checks aligned with the actual job names; obtain separate authorization before changing branch protection.
- **Simplicity**: Apply Clean Code, SOLID, DRY, KISS, and YAGNI pragmatically — abstractions must solve an observed problem.

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Replace Linear with repository-local GSD planning | Keep requirements, phases, plans, progress, and verification close to the code and available to Codex | — Pending |
| Keep Ruby framework-free | Preserve simplicity, transparency, and the project's educational goals | ✓ Good |
| Use dependency-injected provider boundaries | Allow BRAPI and Telegram implementations to change without leaking into business rules | ✓ Good |
| Treat the actual repository as authoritative over historical documentation | Prevent planning against features or files that do not exist | ✓ Good |
| Start with the `BrapiProvider` spec refactor | Resume from the documented next task while avoiding unrelated behavior changes | ✓ Good — completed in Phase 1 |
| Require approval before Git history or external changes | Preserve developer control and the project's incremental learning checkpoints | — Pending |
| Include the complete unattended-monitoring backlog in the first GSD milestone | Deliver a coherent path from the baseline refactor through safe periodic execution | — Pending |
| Require exactly one target type per stock | Avoid ambiguous OR/AND behavior and create a stable identity for alerts | ✓ Good — validated in Phase 2 |
| Re-arm an alert only after a below-target observation | Prevent repeated notifications while allowing a later genuine threshold crossing to notify again | — Pending |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition**:
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone**:
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-12-29 after Phase 4 completion*
