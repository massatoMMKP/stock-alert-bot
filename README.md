# Stock Alert Bot

A one-shot Ruby command that checks configured stock targets using BRAPI and sends reached-target alerts through Telegram. The bot monitors prices; it does not place trades.

## Setup

Install Ruby **3.4.1** (also specified in `.ruby-version`) and Bundler 2.6.6, then run:

```sh
bundle install
```

Set these variables in the process environment, replacing the fictitious placeholders with your own credentials. Do not commit credentials or paste them into issues or logs.

```sh
export BRAPI_TOKEN="example-brapi-token"
export TELEGRAM_BOT_TOKEN="example-telegram-token"
export TELEGRAM_CHAT_ID="example-chat-id"
```

Edit `config/stocks.yml`. Each stock must have exactly one target: either `target_price`, or both `purchase_price` and `target_percentage`.

```yaml
stocks:
  - ticker: PETR4
    target_price: 50.00
  - ticker: WEGE3
    purchase_price: 35.00
    target_percentage: 15
```

Values must be positive YAML numbers. Tickers are normalized and must be unique. For a percentage target, the threshold is purchase price × (1 + percentage / 100). Both threshold and observed price use decimal arithmetic rounded to two places, half up. Equality reaches the target. Invalid entries are reported and skipped; if none are valid, startup fails.

Run once:

```sh
bundle exec ruby bin/bot
```

Real execution contacts BRAPI and may send a Telegram message. The automated test suite uses doubles and does not call either API:

```sh
bundle exec rspec
```

## Operational contract

Each line is one JSON object with `event` and a UTC ISO 8601 `timestamp`. Stock outcomes and summaries go to stdout; configuration and unexpected-error events go to stderr. Example with fictitious data:

```json
{"event":"stock_outcome","timestamp":"2027-01-02T00:00:00Z","ticker":"PETR4","status":"quote_failed","code":"market_data_timeout","message":"Market data request timed out"}
{"event":"summary","timestamp":"2027-01-02T00:00:01Z","checked":1,"alerted":0,"suppressed":0,"below_target":0,"failed":1}
```

Stock statuses are `below_target`, `alerted`, `already_alerted`, `quote_failed`, and `delivery_failed`. Failed outcomes include a stable `code` and safe `message`. Codes are `market_data_transport`, `market_data_timeout`, `market_data_http`, `market_data_invalid_response`, `unknown_ticker`, `market_data_error`, `notification_transport`, `notification_timeout`, `notification_http`, `notification_rejected`, `notification_invalid_response`, and `notification_error`.

`configuration_entry_error` contains `code`, `message`, `item` and `field`. `startup_error` has code `configuration_not_found`, `invalid_yaml`, `no_valid_stocks`, `invalid_configuration` or `missing_credentials`. `unexpected_error` has code `unexpected_error` and a safe `error_type`. When its first stack location is a known project source file, it also includes `file` (a relative path) and `line`; otherwise both are omitted. The source-file allowlist in `bin/bot` must be updated when adding new files whose locations should be reported. Messages do not contain raw requests, credentials or arbitrary exception text. The summary counts checked stocks, not rejected configuration entries.

| Exit | Meaning |
| --- | --- |
| 0 | Run completed without operational failures or rejected entries. |
| 1 | Run completed with at least one failed stock or rejected entry. |
| 2 | Startup failed because configuration or required credentials were missing or invalid. |
| 3 | An unexpected application error stopped the run. |

## Architecture and checks

`bin/bot` wires dependencies and formats events. `Stock` contains target rules; `CheckStockTarget` and `MonitorStocks` coordinate checks using injected collaborators. Infrastructure handles YAML, HTTP, BRAPI and Telegram. Domain and use cases do not depend on concrete providers.

Run the same checks configured for pull requests:

```sh
bundle exec rspec
bundle exec archspec check
bundle exec rubocop lib bin/bot --cache false
bundle exec bundle-audit check --update
```

ArchSpec checks selected constant and component dependencies; an offline RSpec check covers selected `require` boundaries. Neither proves all dynamic dependency injection or metaprogramming is safe. RuboCop currently checks class and module length only, with a 130-line limit for production code; size is a review signal rather than a proof of design quality. The audit updates its advisory database over the network, independently of the offline tests.

Before a release, review the diff for secrets, run the checks above, confirm required CI checks succeeded and verify repository protection separately. A CI workflow alone does not require checks to pass before merging.

## Current limitations

The bot runs once and exits; scheduling is external and has not yet been configured. Alert suppression is not persisted, so repeated executions may send the same alert. Market-data requests use finite timeouts and at most one retry for selected transient failures; Telegram delivery is not automatically retried after ambiguous failures. Delivery cannot be guaranteed exactly once. Provider access, price freshness and quotas depend on your plans and configuration.

Licensed under the [MIT License](LICENSE).
