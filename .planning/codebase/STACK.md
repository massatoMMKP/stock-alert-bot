# Technology Stack

**Analysis Date:** 2026-12-17

## Languages

**Primary:**
- Ruby 3.4.1 - All executable application, domain, infrastructure, and test code in `bin/bot`, `lib/**/*.rb`, and `spec/**/*_spec.rb`.

**Secondary:**
- YAML - Declarative stock monitoring inputs in `config/stocks.yml` and Ruby dependency resolution metadata in `Gemfile.lock`.

## Runtime

**Environment:**
- Ruby 3.4.1 - The checked development runtime used by the executable `bin/bot`; the repository does not pin Ruby through a `.ruby-version` file.
- Single-process command-line execution - `bin/bot` loads configuration, constructs dependencies, checks each configured stock sequentially, and then exits.

**Package Manager:**
- RubyGems 3.6.6 with Bundler 2.6.6 - Dependencies are declared in `Gemfile`.
- Lockfile: present at `Gemfile.lock`, including the `ruby` and `x86_64-darwin-22` platforms.

## Frameworks

**Core:**
- No application framework - `bin/bot` and `lib/**/*.rb` use plain Ruby objects and standard-library components.
- Ruby standard library `Net::HTTP` - Outbound HTTP transport in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `JSON` - Response decoding in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `YAML` - Stock configuration loading in `lib/infrastructure/stock_config.rb`.

**Testing:**
- RSpec 3.13.2 - Test runner, expectations, and mocks for `spec/**/*_spec.rb`; configured by `.rspec` and `spec/spec_helper.rb`.

**Build/Dev:**
- Bundler 2.6.6 - Reproducible dependency installation from `Gemfile.lock`.
- No compilation or asset-build step - run the application directly through `bin/bot` after installing the bundle from `Gemfile`.
- No repository linting or formatting tool is declared in `Gemfile`.

## Key Dependencies

**Critical:**
- Ruby standard library `net/http` - Performs BRAPI GET requests in `lib/infrastructure/market_data/brapi_provider.rb` and Telegram form POST requests in `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `json` - Parses the `results` payload from BRAPI and the `ok` response flag from Telegram in `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb`.
- Ruby standard library `yaml` - Uses `YAML.safe_load_file` to turn `config/stocks.yml` entries into `Stock` instances in `lib/infrastructure/stock_config.rb`.

**Infrastructure:**
- RSpec 3.13.2 - Only external gem declared by `Gemfile`; its locked component versions are recorded in `Gemfile.lock`.
- `diff-lcs` 1.6.2 - Transitive RSpec dependency recorded in `Gemfile.lock` for readable expectation diffs.

## Configuration

**Environment:**
- Runtime credentials are required through `ENV.fetch` in `bin/bot`: `BRAPI_TOKEN`, `TELEGRAM_BOT_TOKEN`, and `TELEGRAM_CHAT_ID`. Missing values stop startup with `KeyError`.
- Stock watch definitions are stored in `config/stocks.yml` with `ticker`, `purchase_price`, and `target_percentage` keys and loaded by `lib/infrastructure/stock_config.rb`.
- No environment loader such as dotenv is declared in `Gemfile`; inject variables into the process that launches `bin/bot`.

**Build:**
- `Gemfile` declares the gem source and RSpec constraint.
- `Gemfile.lock` pins resolved gem versions and Bundler 2.6.6.
- `.rspec` automatically requires `spec/spec_helper.rb` for every test run.

## Platform Requirements

**Development:**
- Use Ruby 3.4-compatible behavior for code under `lib/**/*.rb`; the active mapped environment runs Ruby 3.4.1, but the repository does not provide a version pin.
- Use Bundler 2.6.6 to match `Gemfile.lock`, then run `bundle install` and `bundle exec rspec` against `spec/**/*_spec.rb`.
- Network access to `https://brapi.dev` and `https://api.telegram.org` is required only when executing the real providers wired in `bin/bot`; the provider specs inject HTTP doubles in `spec/infrastructure/market_data/brapi_provider_spec.rb` and `spec/infrastructure/notifications/telegram_provider_spec.rb`.

**Production:**
- No deployment manifest, container definition, scheduler, service manager, or hosting target is present alongside `Gemfile` and `bin/bot`.
- Provide a Ruby process capable of running `bin/bot`, supply the three environment variables consumed by `bin/bot`, and arrange external scheduling if periodic checks are required.

---

*Stack analysis: 2026-12-17*
