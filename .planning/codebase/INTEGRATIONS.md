# External Integrations

**Analysis Date:** 2026-12-17

## APIs & External Services

**Market Data:**
- BRAPI quote API - Supplies the current market price for each ticker checked by `lib/infrastructure/market_data/brapi_provider.rb`.
  - Endpoint: `GET https://brapi.dev/api/quote/{ticker}`, assembled from `BrapiProvider::API_URL` in `lib/infrastructure/market_data/brapi_provider.rb`.
  - SDK/Client: Ruby standard-library `Net::HTTP`, injected through the `http_client:` constructor argument in `lib/infrastructure/market_data/brapi_provider.rb`.
  - Auth: `BRAPI_TOKEN` is read by `bin/bot` and sent as an `Authorization: Bearer ...` header by `lib/infrastructure/market_data/brapi_provider.rb`.
  - Response contract: HTTP status `200`, JSON `results` array, and `regularMarketPrice` field are expected by `lib/infrastructure/market_data/brapi_provider.rb`.
  - Failure contract: non-200 responses raise `MarketDataError`; an empty `results` array raises `StockNotFoundError` from `lib/infrastructure/market_data/market_data_errors.rb`.

**Notifications:**
- Telegram Bot API - Delivers target-reached messages through `lib/infrastructure/notifications/telegram_provider.rb`.
  - Endpoint: form POST to `https://api.telegram.org/bot{token}/sendMessage`, assembled from `TelegramProvider::API_URL` in `lib/infrastructure/notifications/telegram_provider.rb`.
  - SDK/Client: Ruby standard-library `Net::HTTP.post_form`, injected through the `http_client:` constructor argument in `lib/infrastructure/notifications/telegram_provider.rb`.
  - Auth: `TELEGRAM_BOT_TOKEN` is read by `bin/bot` and embedded in the Telegram Bot API request path by `lib/infrastructure/notifications/telegram_provider.rb`.
  - Destination: `TELEGRAM_CHAT_ID` is read by `bin/bot` and sent as the `chat_id` form field by `lib/infrastructure/notifications/telegram_provider.rb`.
  - Response contract: HTTP status `200` and a JSON body with `ok: true` are required by `lib/infrastructure/notifications/telegram_provider.rb`.
  - Failure contract: HTTP errors, `ok: false`, and invalid JSON raise `TelegramProvider::APIError` in `lib/infrastructure/notifications/telegram_provider.rb`.

## Data Storage

**Databases:**
- Not detected - application state is supplied from `config/stocks.yml`; no database client is declared in `Gemfile` or used by `lib/**/*.rb`.

**File Storage:**
- Local filesystem only - `lib/infrastructure/stock_config.rb` reads the YAML file located at `config/stocks.yml`; application code does not write persistent files.

**Caching:**
- None - `lib/infrastructure/market_data/market_data_service.rb` delegates every price lookup directly to its configured provider without a cache layer.

## Authentication & Identity

**Auth Provider:**
- No end-user identity provider - `bin/bot` is a command-line process with no inbound user authentication surface.
- Service credentials are passed through environment variables in `bin/bot`; BRAPI uses a bearer header in `lib/infrastructure/market_data/brapi_provider.rb`, while Telegram authenticates through the bot token embedded in the request URL in `lib/infrastructure/notifications/telegram_provider.rb`.

## Monitoring & Observability

**Error Tracking:**
- None - no error-tracking dependency appears in `Gemfile`, and exceptions from `lib/infrastructure/market_data/brapi_provider.rb` and `lib/infrastructure/notifications/telegram_provider.rb` propagate to `bin/bot`.

**Logs:**
- Standard output only - `bin/bot` prints `Consultando {ticker}...` before each check; no structured logger is configured in `bin/bot` or `lib/**/*.rb`.

## CI/CD & Deployment

**Hosting:**
- Not detected - the repository defines direct execution through `bin/bot` but contains no deployment descriptor next to `Gemfile`.

**CI Pipeline:**
- None detected - the repository test contract is local RSpec configuration through `.rspec` and `spec/spec_helper.rb`.

## Environment Configuration

**Required env vars:**
- `BRAPI_TOKEN` - fetched in `bin/bot` and passed to `BrapiProvider`.
- `TELEGRAM_BOT_TOKEN` - fetched in `bin/bot` and passed to `TelegramProvider`.
- `TELEGRAM_CHAT_ID` - fetched in `bin/bot` and passed to `TelegramProvider`.

**Secrets location:**
- External process environment only - `bin/bot` reads all service credentials with `ENV.fetch`; no secret-management library is declared in `Gemfile` and no repository environment file is present.
- Keep credential values outside `config/stocks.yml`; that file contains non-secret ticker and target configuration consumed by `lib/infrastructure/stock_config.rb`.

## Webhooks & Callbacks

**Incoming:**
- None - `bin/bot` initiates work locally and the repository contains no HTTP server or route layer under `lib/`.

**Outgoing:**
- BRAPI quote request from `lib/infrastructure/market_data/brapi_provider.rb` for each stock processed by `bin/bot`.
- Telegram `sendMessage` request from `lib/infrastructure/notifications/telegram_provider.rb` only when `lib/use_cases/check_stock_target.rb` determines that a percentage target has been reached.
- No callback URL or webhook registration is implemented in `bin/bot` or `lib/**/*.rb`.

---

*Integration audit: 2026-12-17*
