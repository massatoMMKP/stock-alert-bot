source "lib/**/*.rb"

component :domain, in: "lib/domain/**/*.rb"
component :use_cases, in: "lib/use_cases/**/*.rb"
component :infrastructure, in: "lib/infrastructure/**/*.rb"
component :providers, in: ["lib/infrastructure/market_data/brapi_provider.rb", "lib/infrastructure/notifications/telegram_provider.rb"]

domain.cannot_use :infrastructure
domain.cannot_reference_constants "Net::HTTP", "JSON", "YAML", "URI"
use_cases.cannot_use :providers
