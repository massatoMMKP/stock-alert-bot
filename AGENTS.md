<!-- GSD:project-start source:PROJECT.md -->
## Project

**Stock Alert Bot**

Stock Alert Bot is a personal, open-source command-line application written in plain Ruby. It reads a YAML list of financial assets, obtains current prices from BRAPI, evaluates configured targets, and sends alerts through Telegram.

The project is also a practical software-engineering learning environment. Development prioritizes clear architecture, automated tests, incremental delivery, maintainability, resilience, and understanding the reasoning behind each change.

**Core Value:** Reliably notify the user when a configured asset target is reached, without coupling business rules to external providers.

### Constraints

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
<!-- GSD:project-end -->

<!-- GSD:stack-start source:codebase/STACK.md -->
## Technology Stack

## Languages
- Ruby 3.4.1 - All executable application, domain, infrastructure, and test code in `bin/bot`, `lib/**/*.rb`, and `spec/**/*_spec.rb`.
- YAML - Declarative stock monitoring inputs in `config/stocks.yml` and Ruby dependency resolution metadata in `Gemfile.lock`.
## Runtime
- Ruby 3.4.1 - The checked development runtime used by the executable `bin/bot`; the repository does not pin Ruby through a `.ruby-version` file.
- Single-process command-line execution - `bin/bot` loads configuration, constructs dependencies, checks each configured stock sequentially, and then exits.
- RubyGems 3.6.6 with Bundler 2.6.6 - Dependencies are declared in `Gemfile`.
- Lockfile: present at `Gemfile.lock`, including the `ruby` and `x86_64-darwin-22` platforms.
## Frameworks
- No application framework - `bin/bot` and `lib/**/*.rb` use plain Ruby objects and standard-library components.
- Ruby standard library `Net::HTTP` - Outbound HTTP transport in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `JSON` - Response decoding in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `YAML` - Stock configuration loading in `lib/infrastructure/stock_config.rb`.
- RSpec 3.13.2 - Test runner, expectations, and mocks for `spec/**/*_spec.rb`; configured by `.rspec` and `spec/spec_helper.rb`.
- Bundler 2.6.6 - Reproducible dependency installation from `Gemfile.lock`.
- No compilation or asset-build step - run the application directly through `bin/bot` after installing the bundle from `Gemfile`.
- No repository linting or formatting tool is declared in `Gemfile`.
## Key Dependencies
- Ruby standard library `net/http` - Performs BRAPI GET requests in `lib/infrastructure/market_data/brapi_provider.rb` and Telegram form POST requests in `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `json` - Parses the `results` payload from BRAPI and the `ok` response flag from Telegram in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `yaml` - Uses `YAML.safe_load_file` to turn `config/stocks.yml` entries into `Stock` instances in `lib/infrastructure/stock_config.rb`.
- RSpec 3.13.2 - Only external gem declared by `Gemfile`; its locked component versions are recorded in `Gemfile.lock`.
- `diff-lcs` 1.6.2 - Transitive RSpec dependency recorded in `Gemfile.lock` for readable expectation diffs.
## Configuration
- Runtime credentials are required through `ENV.fetch` in `bin/bot`: `BRAPI_TOKEN`, `TELEGRAM_BOT_TOKEN`, and `TELEGRAM_CHAT_ID`. Missing values stop startup with `KeyError`.
- Stock watch definitions are stored in `config/stocks.yml` with `ticker`, `purchase_price`, and `target_percentage` keys and loaded by `lib/infrastructure/stock_config.rb`.
- No environment loader such as dotenv is declared in `Gemfile`; inject variables into the process that launches `bin/bot`.
- `Gemfile` declares the gem source and RSpec constraint.
- `Gemfile.lock` pins resolved gem versions and Bundler 2.6.6.
- `.rspec` automatically requires `spec/spec_helper.rb` for every test run.
## Platform Requirements
- Use Ruby 3.4-compatible behavior for code under `lib/**/*.rb`; the active mapped environment runs Ruby 3.4.1, but the repository does not provide a version pin.
- Use Bundler 2.6.6 to match `Gemfile.lock`, then run `bundle install` and `bundle exec rspec` against `spec/**/*_spec.rb`.
- Network access to `https://brapi.dev` and `https://api.telegram.org` is required only when executing the real providers wired in `bin/bot`; the provider specs inject HTTP doubles in `spec/infrastructure/market_data/brapi_provider_spec.rb` and `spec/infrastructure/notifications/telegram_provider_spec.rb`.
- No deployment manifest, container definition, scheduler, service manager, or hosting target is present alongside `Gemfile` and `bin/bot`.
- Provide a Ruby process capable of running `bin/bot`, supply the three environment variables consumed by `bin/bot`, and arrange external scheduling if periodic checks are required.
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

## Naming Patterns
- Use lowercase `snake_case.rb` names that match the primary class or module: `lib/domain/stock.rb`, `lib/use_cases/check_stock_target.rb`, and `lib/infrastructure/notifications/telegram_provider.rb`.
- Mirror the implementation path under `spec/` and append `_spec.rb`: `lib/infrastructure/market_data/brapi_provider.rb` maps to `spec/infrastructure/market_data/brapi_provider_spec.rb`.
- Name provider interfaces and implementations by responsibility: `MarketDataProvider` in `lib/infrastructure/market_data/market_data_provider.rb` and `BrapiProvider` in `lib/infrastructure/market_data/brapi_provider.rb`.
- Use `snake_case` for methods: `price_for` in `lib/infrastructure/market_data/market_data_service.rb`, `send_message` in `lib/infrastructure/notifications/telegram_provider.rb`, and `build_stock` in `lib/infrastructure/stock_config.rb`.
- Add `?` to boolean query methods: `target_reached?` and `price_target_reached?` in `lib/domain/stock.rb`.
- Use `call` for the use-case entry method, as in `lib/use_cases/check_stock_target.rb`.
- Keep internal helpers private below a `private` marker, as with `fetch_response` in `lib/infrastructure/market_data/brapi_provider.rb` and `validate_response` in `lib/infrastructure/notifications/telegram_provider.rb`.
- Use descriptive `snake_case` locals and parameters: `current_price`, `purchase_price`, `target_percentage`, and `http_client` across `lib/`.
- Store constructor dependencies in matching instance variables: `@provider` in `lib/infrastructure/market_data/market_data_service.rb`, `@http_client` in `lib/infrastructure/market_data/brapi_provider.rb`, and `@notifier` in `lib/use_cases/check_stock_target.rb`.
- Use keyword arguments for constructors, including optional defaults where appropriate: `Stock#initialize` in `lib/domain/stock.rb` and `BrapiProvider#initialize` in `lib/infrastructure/market_data/brapi_provider.rb`.
- Use `CamelCase` for classes and modules: `Stock`, `CheckStockTarget`, `NotificationService`, and `MarketDataProvider` in their corresponding files under `lib/`.
- Use `SCREAMING_SNAKE_CASE` for immutable service endpoints: `API_URL` in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Name domain-specific exceptions with an `Error` suffix: `MarketDataError`, `StockNotFoundError`, and `TelegramProvider::APIError` in `lib/infrastructure/`.
## Code Style
- No automatic formatter is configured; no `.rubocop.yml` or formatter dependency is present in `Gemfile` or `Gemfile.lock`.
- Follow the existing two-space indentation used throughout `lib/`, `spec/`, and `bin/bot`.
- Use double quotes for ordinary Ruby strings and interpolation, as in `lib/infrastructure/notifications/notification_service.rb`; single quotes appear only inside the `format('%.2f', current_price)` expression in that file.
- Split multiline constructor calls, hashes, and chained RSpec expectations one argument or call per line, following `lib/infrastructure/notifications/telegram_provider.rb` and `spec/infrastructure/notifications/telegram_provider_spec.rb`.
- Separate logical sections with blank lines: requires, class declaration, constants, public methods, `private`, and helper methods, as demonstrated in `lib/infrastructure/market_data/brapi_provider.rb`.
- No lint tool or lint command is configured in `Gemfile`, `.rspec`, or the repository root.
- Treat the established Ruby layout in `lib/` and the passing RSpec suite in `spec/` as the current style guardrails; do not claim RuboCop enforcement until it is explicitly added.
## Import Organization
- No path aliases, autoloader, or framework loader is configured. Use `require_relative` from the consuming file and keep the path aligned with the `lib/` hierarchy.
- The `.rspec` file adds `spec_helper` automatically via `--require spec_helper`; specs still require it explicitly, and new specs should follow that repository convention.
## Error Handling
- Define integration-specific exception classes near the adapter boundary: market-data errors live in `lib/infrastructure/market_data/market_data_errors.rb`, while Telegram errors are nested in `TelegramProvider` in `lib/infrastructure/notifications/telegram_provider.rb`.
- Validate external HTTP status before parsing response data and raise a descriptive exception containing the status code, following both provider implementations under `lib/infrastructure/`.
- Translate low-level parsing failures into provider-level errors: `JSON::ParserError` becomes `TelegramProvider::APIError` in `lib/infrastructure/notifications/telegram_provider.rb`.
- Use `Hash#fetch` when required configuration or response keys must exist, as in `lib/infrastructure/stock_config.rb` and `lib/infrastructure/market_data/brapi_provider.rb`.
- Use guard clauses for early exits and failures: `return unless` in `lib/use_cases/check_stock_target.rb`, `return ... unless @token` in `lib/infrastructure/market_data/brapi_provider.rb`, and `raise ... unless` in provider validation.
## Logging
- User-facing progress is printed with `puts` only at the executable boundary in `bin/bot`.
- Domain, use-case, service, and provider classes under `lib/` do not log. Keep business logic free of console output; add operational messages at the entry point unless a dedicated logger is introduced.
## Comments
- Production files under `lib/` rely on small methods and descriptive names rather than inline comments. Continue to comment only when intent cannot be expressed through naming and structure.
- The long comments in `spec/spec_helper.rb` are generated RSpec configuration guidance, not a production-code convention.
- Not applicable to this Ruby project. No YARD/RDoc annotations are used in `lib/`; keep public APIs understandable through class, method, and keyword-argument names.
## Function Design
## Module Design
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

## System Overview
```text
```
## Component Responsibilities
| Component | Responsibility | File |
|-----------|----------------|------|
| Composition root | Loads dependencies and configuration, constructs adapters and services, then processes configured stocks sequentially | `bin/bot` |
| Stock | Holds a ticker and target inputs and evaluates percentage or absolute-price thresholds | `lib/domain/stock.rb` |
| CheckStockTarget | Coordinates one price lookup and conditionally sends one notification | `lib/use_cases/check_stock_target.rb` |
| StockConfig | Converts YAML stock entries into `Stock` domain objects | `lib/infrastructure/stock_config.rb` |
| MarketDataService | Provides the market-data boundary used by the use case and delegates to an injected provider | `lib/infrastructure/market_data/market_data_service.rb` |
| MarketDataProvider | Defines the provider protocol through `#price_for` | `lib/infrastructure/market_data/market_data_provider.rb` |
| BrapiProvider | Implements market-price retrieval over BRAPI HTTP and translates response failures to domain-specific exceptions | `lib/infrastructure/market_data/brapi_provider.rb` |
| NotificationService | Formats a stock alert and delegates delivery to an injected provider | `lib/infrastructure/notifications/notification_service.rb` |
| NotificationProvider | Defines the provider protocol through `#send_message` | `lib/infrastructure/notifications/notification_provider.rb` |
| TelegramProvider | Sends notifications through Telegram HTTP and validates Telegram responses | `lib/infrastructure/notifications/telegram_provider.rb` |
## Pattern Overview
- `bin/bot` is the sole composition root; it creates concrete infrastructure objects and injects them inward.
- `CheckStockTarget` depends on behavioral collaborators (`price_for`, `notify`) instead of concrete provider classes.
- External APIs are isolated behind service/provider pairs under `lib/infrastructure/`.
- The domain model has no HTTP, YAML, environment, or notification dependencies.
- Files are loaded explicitly with `require_relative`; there is no framework autoloader or application namespace.
## Layers
- Purpose: Assemble the object graph and run the stock-checking loop.
- Location: `bin/bot`
- Contains: Environment reads, configuration path resolution, concrete dependency selection, and console progress output.
- Depends on: `StockConfig`, both service/provider pairs, and `CheckStockTarget`.
- Used by: A shell or process runner invoking the executable directly.
- Purpose: Express the stock target checking workflow without knowing HTTP or serialization details.
- Location: `lib/use_cases/check_stock_target.rb`
- Contains: `CheckStockTarget#call`.
- Depends on: Injected market-data and notification collaborators and the public `Stock` interface.
- Used by: `bin/bot` and `spec/use_cases/check_stock_target_spec.rb`.
- Purpose: Represent a configured stock and calculate whether a target has been reached.
- Location: `lib/domain/stock.rb`
- Contains: `Stock`, percentage calculation, percentage-target evaluation, and absolute-price evaluation.
- Depends on: Ruby core numeric behavior only.
- Used by: `StockConfig`, `CheckStockTarget`, notification formatting, and domain/use-case specs.
- Purpose: Read external configuration and adapt HTTP APIs to small application-facing protocols.
- Location: `lib/infrastructure/`
- Contains: YAML loading, provider protocols, delegating services, concrete BRAPI and Telegram adapters, and API error types.
- Depends on: Ruby standard-library `yaml`, `net/http`, `json`, and `uri`, plus `Stock` for configuration mapping.
- Used by: `bin/bot`; concrete classes are tested under `spec/infrastructure/`.
## Data Flow
### Primary Stock Monitoring Path
### Configuration Flow
### Provider Substitution Flow
- Runtime state is held in short-lived object instance variables and local variables.
- Stock definitions are loaded fresh from `config/stocks.yml` for each process run.
- There is no database, cache, job state, retry state, or persisted notification history.
## Key Abstractions
- Purpose: Encapsulate target calculations for one ticker.
- Examples: `lib/domain/stock.rb`, `spec/domain/stock_spec.rb`.
- Pattern: Domain entity initialized through keyword arguments.
- Purpose: Expose a stable `price_for(ticker)` operation independently of the external quote source.
- Examples: `lib/infrastructure/market_data/market_data_provider.rb`, `lib/infrastructure/market_data/market_data_service.rb`.
- Pattern: Ruby module as an explicit interface plus constructor injection.
- Purpose: Expose `send_message(message)` independently of the delivery channel.
- Examples: `lib/infrastructure/notifications/notification_provider.rb`, `lib/infrastructure/notifications/notification_service.rb`.
- Pattern: Ruby module as an explicit interface plus constructor injection.
- Purpose: Translate application calls into provider-specific HTTP requests and translate provider responses into values or exceptions.
- Examples: `lib/infrastructure/market_data/brapi_provider.rb`, `lib/infrastructure/notifications/telegram_provider.rb`.
- Pattern: Adapter with an injectable `Net::HTTP`-compatible client.
## Entry Points
- Location: `bin/bot`
- Triggers: Direct process execution through its Ruby shebang or `ruby bin/bot`.
- Responsibilities: Load files, read required environment variables, load YAML configuration, wire concrete implementations, print lookup progress, and process every configured stock.
- Location: `.rspec`
- Triggers: `bundle exec rspec`.
- Responsibilities: Load `spec/spec_helper.rb` and discover specs under `spec/`.
## Architectural Constraints
- **Threading:** Execution is synchronous and single-threaded; the `stocks.each` loop in `bin/bot` waits for every BRAPI lookup and possible Telegram request before advancing.
- **Global state:** Concrete classes and modules are top-level constants; API base URLs and error classes are also global constants. There is no mutable application singleton.
- **Circular imports:** Not detected. Dependencies point from the executable toward infrastructure/application/domain, while infrastructure configuration alone imports the domain entity.
- **Loading:** Use explicit `require_relative` statements. New runtime files must be added to the composition root or required by their direct consumer because no autoloader exists.
- **Process lifecycle:** One invocation performs one pass through configuration and exits; scheduling or continuous polling must be supplied outside this codebase.
- **Dependency direction:** Keep `lib/domain/` independent of `lib/infrastructure/`; place external I/O behind injected collaborators rather than importing concrete adapters into use cases.
## Anti-Patterns
### Absolute Target Exists Outside the Active Workflow
### Composition Root Owns Iteration and Presentation
### Service Wrappers Add No Policy
## Error Handling
- BRAPI non-200 responses raise `MarketDataError`, and empty quote results raise `StockNotFoundError` from `lib/infrastructure/market_data/market_data_errors.rb`.
- Telegram non-200 responses, rejected messages, and invalid JSON raise `TelegramProvider::APIError` from `lib/infrastructure/notifications/telegram_provider.rb`.
- JSON structure errors, YAML errors, missing environment variables, and network exceptions propagate unchanged.
- Because `bin/bot` has no per-stock rescue, one exception stops the remaining stock loop.
## Cross-Cutting Concerns
<!-- GSD:architecture-end -->

<!-- GSD:skills-start source:skills/ -->
## Project Skills

No project skills found. Add skills to any of: `.claude/skills/`, `.agents/skills/`, `.cursor/skills/`, `.github/skills/`, or `.codex/skills/` with a `SKILL.md` index file.
<!-- GSD:skills-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->



<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
