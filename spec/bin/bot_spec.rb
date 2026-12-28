require "spec_helper"
require_relative "../../lib/infrastructure/stock_config"
require_relative "../../lib/infrastructure/market_data/market_data_service"
require_relative "../../lib/infrastructure/market_data/brapi_provider"
require_relative "../../lib/use_cases/check_stock_target"
require_relative "../../lib/infrastructure/notifications/notification_service"
require_relative "../../lib/infrastructure/notifications/telegram_provider"

RSpec.describe "bin/bot" do
  before do
    empty_result = StockConfig::Result.new(stocks: [], errors: [])
    loader = instance_double(StockConfig, load: empty_result)

    allow(StockConfig).to receive(:new).and_return(loader)
    allow(TelegramProvider).to receive(:new).and_return(double("TelegramProvider"))
    allow(NotificationService).to receive(:new).and_return(double("NotificationService"))
    allow(BrapiProvider).to receive(:new).and_return(double("BrapiProvider"))
    allow(MarketDataService).to receive(:new).and_return(double("MarketDataService"))
    allow(CheckStockTarget).to receive(:new).and_return(double("CheckStockTarget"))
    allow(ENV).to receive(:fetch).and_return("test-value")

    load File.expand_path("../../bin/bot", __dir__)
  end

  describe ".run" do
    let(:config_path) { "/tmp/stocks.yml" }
    let(:stock_config_class) { class_double(StockConfig) }
    let(:telegram_provider_class) { class_double(TelegramProvider) }
    let(:notification_service_class) { class_double(NotificationService) }
    let(:brapi_provider_class) { class_double(BrapiProvider) }
    let(:market_data_service_class) { class_double(MarketDataService) }
    let(:use_case_class) { class_double(CheckStockTarget) }

    it "emits every entry error before processing retained stocks" do
      events = []
      first_stock = instance_double(Stock, ticker: "PETR4")
      second_stock = instance_double(Stock, ticker: "WEGE3")
      first_error = double("EntryError", to_s: "first error")
      second_error = double("EntryError", to_s: "second error")
      result = StockConfig::Result.new(
        stocks: [first_stock, second_stock],
        errors: [first_error, second_error]
      )
      loader = instance_double(StockConfig)
      allow(loader).to receive(:load) do
        events << :configuration_loaded
        result
      end
      allow(stock_config_class).to receive(:new)
        .with(path: config_path)
        .and_return(loader)

      telegram_provider = double("TelegramProvider")
      notifier = double("NotificationService")
      brapi_provider = double("BrapiProvider")
      market_data = double("MarketDataService")
      use_case = double("CheckStockTarget")
      env = {
        "TELEGRAM_BOT_TOKEN" => "telegram-token",
        "TELEGRAM_CHAT_ID" => "chat-id",
        "BRAPI_TOKEN" => "brapi-token"
      }

      allow(telegram_provider_class).to receive(:new)
        .with(token: "telegram-token", chat_id: "chat-id")
        .and_return(telegram_provider)
      allow(notification_service_class).to receive(:new)
        .with(provider: telegram_provider)
        .and_return(notifier)
      allow(brapi_provider_class).to receive(:new)
        .with(token: "brapi-token")
        .and_return(brapi_provider)
      allow(market_data_service_class).to receive(:new)
        .with(provider: brapi_provider)
        .and_return(market_data)
      allow(use_case_class).to receive(:new)
        .with(market_data: market_data, notifier: notifier)
        .and_return(use_case)
      allow(use_case).to receive(:call) { |stock| events << [:processed, stock.ticker] }

      status = StockAlertBot.run(
        config_path: config_path,
        env: env,
        warning: ->(message) { events << [:warning, message] },
        output: ->(message) { events << [:output, message] },
        stock_config_class: stock_config_class,
        telegram_provider_class: telegram_provider_class,
        notification_service_class: notification_service_class,
        brapi_provider_class: brapi_provider_class,
        market_data_service_class: market_data_service_class,
        use_case_class: use_case_class
      )

      expect(status).to eq(0)
      expect(events).to eq([
        :configuration_loaded,
        [:warning, "first error"],
        [:warning, "second error"],
        [:output, "Consultando PETR4..."],
        [:processed, "PETR4"],
        [:output, "Consultando WEGE3..."],
        [:processed, "WEGE3"]
      ])
    end

    it "reports an expected fatal configuration error before credentials or providers" do
      loader = instance_double(StockConfig)
      allow(loader).to receive(:load)
        .and_raise(StockConfig::ConfigurationError, "clean configuration failure")
      allow(stock_config_class).to receive(:new)
        .with(path: config_path)
        .and_return(loader)
      env = double("ENV")

      expect(env).not_to receive(:fetch)
      expect(telegram_provider_class).not_to receive(:new)
      expect(brapi_provider_class).not_to receive(:new)

      status = nil
      expect do
        status = StockAlertBot.run(
          config_path: config_path,
          env: env,
          stock_config_class: stock_config_class,
          telegram_provider_class: telegram_provider_class,
          notification_service_class: notification_service_class,
          brapi_provider_class: brapi_provider_class,
          market_data_service_class: market_data_service_class,
          use_case_class: use_case_class
        )
      end.to output("clean configuration failure\n").to_stderr

      expect(status).to eq(1)
    end

    it "does not swallow unexpected programming errors" do
      loader = instance_double(StockConfig)
      allow(loader).to receive(:load).and_raise(RuntimeError, "unexpected failure")
      allow(stock_config_class).to receive(:new)
        .with(path: config_path)
        .and_return(loader)

      expect do
        StockAlertBot.run(
          config_path: config_path,
          stock_config_class: stock_config_class,
          telegram_provider_class: telegram_provider_class,
          notification_service_class: notification_service_class,
          brapi_provider_class: brapi_provider_class,
          market_data_service_class: market_data_service_class,
          use_case_class: use_case_class
        )
      end.to raise_error(RuntimeError, "unexpected failure")
    end
  end
end
