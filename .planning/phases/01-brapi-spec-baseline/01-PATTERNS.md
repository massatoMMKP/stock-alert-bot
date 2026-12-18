# Phase 1: BRAPI Spec Baseline - Pattern Map

**Mapped:** 2026-12-18
**Files analyzed:** 1 modified file
**Analogs found:** 1 / 1

## File Classification

| Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `spec/infrastructure/market_data/brapi_provider_spec.rb` | provider unit test | synchronous request-response | `spec/infrastructure/notifications/telegram_provider_spec.rb` | exact role and data-flow match |

No new source, helper, shared-example, or configuration file belongs to this phase.

## Pattern Assignments

### `spec/infrastructure/market_data/brapi_provider_spec.rb` (provider unit test, synchronous request-response)

**Primary analog:** `spec/infrastructure/notifications/telegram_provider_spec.rb`

**Spec imports and unit structure** (`telegram_provider_spec.rb`, lines 1-16):

```ruby
require "spec_helper"
require "uri"
require_relative "../../../lib/infrastructure/notifications/telegram_provider"

RSpec.describe TelegramProvider do
  subject(:provider) do
    described_class.new(
      token: "fake-token",
      chat_id: "123456",
      http_client: http_client
    )
  end

  let(:http_client) { double("HTTP Client") }

  describe "#send_message" do
```

Apply the same existing structure already present in the target: explicit requires, named `subject`, injected HTTP double, lazy `let` values, public-method `describe`, and behavior-oriented contexts. Do not introduce helpers or shared examples.

**Context-sensitive response pattern** (`telegram_provider_spec.rb`, lines 42-50):

```ruby
context "when Telegram returns an HTTP error" do
  let(:response) do
    double("Response", code: "500")
  end

  it "raises an API error" do
    allow(http_client)
      .to receive(:post_form)
      .and_return(response)
```

The target already follows this pattern by overriding `let(:response)` inside each error context. The new shared `before` must remain inside `describe "#price_for"` and return `response`, so RSpec resolves the appropriate context override for each example:

```ruby
describe "#price_for" do
  before do
    allow(http_client)
      .to receive(:get_response)
      .and_return(response)
  end

  # existing contexts remain in place
end
```

This is the only new setup shape required by the phase. Remove the identical local `allow` chains currently at target lines 66-68 and 89-91; do not move or rewrite any other example content.

**Successful request expectation pattern** (`telegram_provider_spec.rb`, lines 26-38):

```ruby
it "sends the message to the Telegram API" do
  expect(http_client)
    .to receive(:post_form)
    .with(
      URI("https://api.telegram.org/botfake-token/sendMessage"),
      {
        "chat_id" => "123456",
        "text" => "PETR4 atingiu R$ 56.00"
      }
    )
    .and_return(response)

  provider.send_message("PETR4 atingiu R$ 56.00")
end
```

Preserve the target's equivalent pre-call `expect(...).to receive(:get_response).with(...).and_return(response)` chains verbatim. In particular:

- target lines 35-38 continue proving the unauthenticated BRAPI URL;
- target lines 48-54 continue proving the exact Authorization header;
- the explicit expectations may coexist with the broader shared `allow` because the expectations are the behavior assertions for those success examples.

**Delegation expectation corroboration** (`market_data_service_spec.rb`, lines 12-18):

```ruby
it "delegates the stock price lookup to the provider" do
  expect(provider)
    .to receive(:price_for)
    .with("PETR4")
    .and_return(56.00)

  expect(market_data_service.price_for("PETR4")).to eq(56.00)
end
```

This confirms the repository convention of checking an interaction with a pre-call message expectation rather than converting it to a spy and `have_received` assertion.

**Exact error assertion pattern** (`telegram_provider_spec.rb`, lines 47-57):

```ruby
it "raises an API error" do
  allow(http_client)
    .to receive(:post_form)
    .and_return(response)

  expect {
    provider.send_message("PETR4 atingiu R$ 56.00")
  }.to raise_error(
    TelegramProvider::APIError,
    "Telegram request failed with status 500"
  )
end
```

Preserve both target error blocks' `expect { ... }.to raise_error(ErrorClass, "exact message")` assertions verbatim. Only their duplicated local HTTP arrangements are removed.

## Shared Patterns

### HTTP isolation

**Source:** `spec/infrastructure/notifications/telegram_provider_spec.rb`, lines 14 and 27-36  
**Apply to:** `spec/infrastructure/market_data/brapi_provider_spec.rb`

Provider specs inject a plain HTTP double and stub or expect only that double. No test in this phase may issue a live request.

### Arrangement versus behavioral interaction

**Sources:**

- `spec/infrastructure/notifications/telegram_provider_spec.rb`, lines 27-36 and 48-50
- `spec/infrastructure/market_data/market_data_service_spec.rb`, lines 13-16

Use `allow(...).to receive` for shared response arrangement. Retain `expect(...).to receive(...).with(...)` where the request itself is asserted. Do not introduce spies, `have_received`, verifying doubles, or a new abstraction.

### Context-local lazy overrides

**Source:** `spec/infrastructure/notifications/telegram_provider_spec.rb`, lines 42-45, 61-67, and 84-90  
**Apply to:** the HTTP-error and no-stock-data contexts in the target

Keep response variants in local `let(:response)` blocks. The shared `before` refers to `response`, allowing the closest context definition to supply the value without conditionals or helper methods.

### Formatting

**Source:** all three infrastructure analogs  
**Apply to:** the only inserted `before` block

Use two-space indentation and one chained RSpec call per line. Preserve existing context order, example names, blank lines, doubles, assertions, and imports.

## Verification Pattern

Run the narrow command before the complete offline suite:

```bash
bundle exec rspec spec/infrastructure/market_data/brapi_provider_spec.rb
bundle exec rspec
```

The plan must report the real results of both commands. There is no lint command configured. No production file should appear in the change set.

## No Analog Found

None. The notification provider spec is a direct provider-test analogue, and the two service specs corroborate the repository's pre-call message-expectation convention.

## Metadata

**Analog search scope:** `spec/infrastructure/market_data/`, `spec/infrastructure/notifications/`, `.planning/codebase/`  
**Files read:** target spec, 3 infrastructure spec analogs, testing conventions, coding conventions  
**Pattern extraction date:** 2026-12-18

