# Testing Patterns

**Analysis Date:** 2026-12-17

## Test Framework

**Runner:**
- RSpec 3.13.2, with `rspec-core` 3.13.6, `rspec-expectations` 3.13.5, and `rspec-mocks` 3.13.8 locked in `Gemfile.lock`.
- Config: `.rspec` loads `spec/spec_helper.rb`; active helper settings enable chained matcher descriptions, verified partial doubles, and shared-context metadata inheritance.

**Assertion Library:**
- RSpec Expectations, configured in `spec/spec_helper.rb` and used through `expect(...).to`, `raise_error`, `eq`, `be true`, `be false`, and message expectations throughout `spec/`.

**Run Commands:**
```bash
bundle exec rspec                         # Run all tests
bundle exec rspec spec/domain/stock_spec.rb  # Run one spec file
bundle exec rspec spec/domain/stock_spec.rb:16 # Run one example by line
```
- Watch mode: Not configured; no Guard or equivalent dependency appears in `Gemfile.lock`.
- Coverage: Not configured; no SimpleCov dependency or setup appears in `Gemfile.lock` or `spec/spec_helper.rb`.
- Current verified baseline: 17 examples and 0 failures under Ruby 3.4.1.

## Test File Organization

**Location:**
- Tests live in the separate `spec/` tree and mirror the source layers under `lib/`: domain tests in `spec/domain/`, use-case tests in `spec/use_cases/`, and adapter/service tests in `spec/infrastructure/`.
- Shared RSpec configuration lives in `spec/spec_helper.rb`.

**Naming:**
- Name files after the implementation with `_spec.rb`: `spec/domain/stock_spec.rb`, `spec/use_cases/check_stock_target_spec.rb`, and `spec/infrastructure/market_data/brapi_provider_spec.rb`.
- Use `RSpec.describe ClassName` for the unit under test and `describe "#instance_method"` for its public behavior.

**Structure:**
```text
spec/
├── spec_helper.rb
├── domain/
│   └── stock_spec.rb
├── use_cases/
│   └── check_stock_target_spec.rb
└── infrastructure/
    ├── stock_config_spec.rb
    ├── market_data/
    │   ├── brapi_provider_spec.rb
    │   └── market_data_service_spec.rb
    └── notifications/
        ├── notification_service_spec.rb
        └── telegram_provider_spec.rb
```

## Test Structure

**Suite Organization:**
```ruby
RSpec.describe CheckStockTarget do
  subject(:use_case) do
    described_class.new(
      market_data: market_data,
      notifier: notifier
    )
  end

  let(:market_data) { double("MarketData") }
  let(:notifier) { double("Notifier") }

  describe "#call" do
    context "when the percentage target is reached" do
      it "sends a notification" do
        allow(market_data)
          .to receive(:price_for)
          .with("WEGE3")
          .and_return(48.00)

        expect(notifier)
          .to receive(:notify)
          .with(stock, 48.00)

        use_case.call(stock)
      end
    end
  end
end
```
This structure is taken from `spec/use_cases/check_stock_target_spec.rb` and is representative of the suite.

**Patterns:**
- Define a named `subject` for the unit under test, normally constructed with lazy `let` dependencies; examples appear in every service, provider, use-case, and configuration spec under `spec/`.
- Use `described_class.new` instead of repeating the class constant inside setup, as in `spec/domain/stock_spec.rb` and `spec/infrastructure/market_data/brapi_provider_spec.rb`.
- Group scenario branches with behavior-oriented `context "when ..."` blocks, especially for provider responses and target decisions.
- Keep success-path expectations specific to returned values or collaborator calls, and error-path expectations specific to exception class and message.
- Use `after` cleanup for resources created by a test, such as `file.close!` in `spec/infrastructure/stock_config_spec.rb`.

## Mocking

**Framework:** RSpec Mocks, with `verify_partial_doubles = true` in `spec/spec_helper.rb`.

**Patterns:**
```ruby
let(:http_client) { double("HTTP Client") }

expect(http_client)
  .to receive(:get_response)
  .with(URI("https://brapi.dev/api/quote/PETR4"))
  .and_return(response)

expect {
  provider.price_for("WEGE3")
}.to raise_error(
  MarketDataError,
  "API request failed with status 401"
)
```
The interaction and error patterns above come from `spec/infrastructure/market_data/brapi_provider_spec.rb`.

**What to Mock:**
- Mock injected external transports so specs never call live APIs: `http_client` is doubled in `spec/infrastructure/market_data/brapi_provider_spec.rb` and `spec/infrastructure/notifications/telegram_provider_spec.rb`.
- Mock service/provider collaborators when testing delegation in `spec/infrastructure/market_data/market_data_service_spec.rb` and `spec/infrastructure/notifications/notification_service_spec.rb`.
- Mock the market-data and notification boundaries around the use case in `spec/use_cases/check_stock_target_spec.rb`.
- Use lightweight response doubles with only the required `code` and `body` methods for adapter scenarios.
- Prefer `expect(...).to receive` when the interaction itself is the behavior under test; use `allow(...).to receive` to arrange inputs before asserting a return value, raised error, or absence of another interaction.

**What NOT to Mock:**
- Do not mock the domain object when its real behavior is relevant to orchestration; `spec/use_cases/check_stock_target_spec.rb` uses a real `Stock`.
- Do not mock numeric calculations or value formatting. Assert their concrete results in `spec/domain/stock_spec.rb` and `spec/infrastructure/notifications/notification_service_spec.rb`.
- Do not call BRAPI or Telegram over the network. All integration adapters accept an injected HTTP client specifically so their protocol behavior can be tested locally.
- Do not mock `YAML.safe_load_file` in the configuration test; use a temporary file as `spec/infrastructure/stock_config_spec.rb` does.

## Fixtures and Factories

**Test Data:**
```ruby
let(:file) { Tempfile.new(["stocks", ".yml"]) }

file.write(<<~YAML)
  stocks:
    - ticker: PETR4
      purchase_price: 40.0
      target_percentage: 20
YAML
file.flush
```
This temporary configuration pattern is used in `spec/infrastructure/stock_config_spec.rb`.

**Location:**
- No fixture directory, factory library, or shared factory definitions are present.
- Keep small test values inline with `let` or inside the example, following the existing specs. Use `Tempfile` for filesystem inputs and close it in `after`.

## Coverage

**Requirements:** None enforced. No percentage threshold, coverage dependency, or coverage task is configured in `Gemfile`, `Gemfile.lock`, `.rspec`, or `spec/spec_helper.rb`.

**View Coverage:**
```bash
# Not available until a coverage tool such as SimpleCov is added and configured.
```

## Test Types

**Unit Tests:**
- The suite is predominantly unit-level. `spec/domain/stock_spec.rb` checks domain predicates; `spec/use_cases/check_stock_target_spec.rb` checks orchestration; service specs check delegation; provider specs check request construction, response parsing, and error translation with mocked HTTP.
- Configuration parsing in `spec/infrastructure/stock_config_spec.rb` uses a real temporary YAML file and is the closest test to a small component integration.

**Integration Tests:**
- No live external-service, multi-process, or full composition-root integration tests are present.
- The adapter specs under `spec/infrastructure/market_data/` and `spec/infrastructure/notifications/` validate integration protocol shapes without network access.
- `bin/bot` has no automated test exercising the complete configuration-to-notification flow.

**E2E Tests:**
- Not used. No E2E framework or executable-level test is configured.

## Common Patterns

**Async Testing:**
```ruby
# Not applicable: the current implementation and specs are synchronous.
```
- Provider calls, use-case execution, and notification delivery are synchronous in `lib/` and are invoked directly in `spec/`.

**Error Testing:**
```ruby
expect {
  provider.send_message("PETR4 atingiu R$ 56.00")
}.to raise_error(
  TelegramProvider::APIError,
  "Telegram rejected the message"
)
```
- Assert both the exception class and exact message, as in `spec/infrastructure/notifications/telegram_provider_spec.rb` and `spec/infrastructure/market_data/brapi_provider_spec.rb`.
- Arrange an error response with a response double and stub only the external client call required to reach the branch.

---

*Testing analysis: 2026-12-17*
