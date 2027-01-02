require "spec_helper"
require "open3"
require "rbconfig"
require_relative "../../lib/infrastructure/stock_config"
require_relative "../../lib/infrastructure/market_data/market_data_service"
require_relative "../../lib/infrastructure/market_data/brapi_provider"
require_relative "../../lib/use_cases/check_stock_target"
require_relative "../../lib/use_cases/monitor_stocks"
require_relative "../../lib/infrastructure/notifications/notification_service"
require_relative "../../lib/infrastructure/notifications/telegram_provider"
load File.expand_path("../../bin/bot", __dir__)

RSpec.describe "bin/bot" do
  it "returns exit 2 from the real executable when credentials are missing" do
    environment = { "BRAPI_TOKEN" => nil, "TELEGRAM_BOT_TOKEN" => nil, "TELEGRAM_CHAT_ID" => nil }
    stdout, stderr, status = Open3.capture3(environment, RbConfig.ruby, File.expand_path("../../bin/bot", __dir__))
    expect(status.exitstatus).to eq(2)
    expect(stdout).to be_empty
    expect(JSON.parse(stderr)).to include("event" => "startup_error", "code" => "missing_credentials")
  end

  it "preserves the process exit code for each execution result" do
    path = File.expand_path("../../bin/bot", __dir__)
    [0, 1, 2, 3].each do |expected|
      script = "load ARGV.fetch(0); exit StockAlertBot.execute(runner: -> { #{expected} })"
      _, _, status = Open3.capture3(RbConfig.ruby, "-e", script, path)
      expect(status.exitstatus).to eq(expected)
    end
  end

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

  end

  describe ".run" do
    it "reports distinct safe startup errors without exposing exception messages" do
      cases = {
        StockConfig::MissingFileError => ["configuration_not_found", "Configuration file not found"],
        StockConfig::InvalidYamlError => ["invalid_yaml", "Configuration YAML is invalid"],
        StockConfig::NoValidStocksError => ["no_valid_stocks", "No valid stocks configured"]
      }
      cases.each do |error_class, (code, message)|
        loader = double("loader")
        allow(loader).to receive(:load).and_raise(error_class, "secret-content")
        config_class = double("configuration class", new: loader)
        warnings = []
        status = StockAlertBot.run(stock_config_class: config_class, warning: ->(line) { warnings << line })
        expect(status).to eq(2)
        expect(JSON.parse(warnings.fetch(0))).to include("code" => code, "message" => message)
        expect(warnings.join).not_to include("secret-content")
      end
    end

    it "returns startup failure for missing credentials without constructing providers" do
      expect(TelegramProvider).not_to receive(:new)
      warnings = []
      expect(StockAlertBot.run(env: {}, warning: ->(line) { warnings << line })).to eq(2)
      expect(JSON.parse(warnings.fetch(0))).to include("event" => "startup_error", "code" => "missing_credentials")
    end

    it "identifies a rejected configuration entry without exposing its contents" do
      stock = instance_double(Stock, ticker: "PETR4")
      rejected = StockConfig::EntryError.new(path: "secret-path", item: 2, ticker: "secret-token", field: "ticker", reason: "invalid format; expected four letters followed by one or two digits")
      result = StockConfig::Result.new(stocks: [stock], errors: [rejected])
      allow(StockConfig).to receive(:new).and_return(instance_double(StockConfig, load: result))
      checker = double("CheckStockTarget", call: :below_target)
      allow(CheckStockTarget).to receive(:new).and_return(checker)
      warnings = []
      status = StockAlertBot.run(env: { "TELEGRAM_BOT_TOKEN" => "fake", "TELEGRAM_CHAT_ID" => "fake", "BRAPI_TOKEN" => "fake" }, warning: ->(line) { warnings << line }, output: ->(_line) {})
      expect(status).to eq(1)
      expect(JSON.parse(warnings.fetch(0))).to include("item" => 2, "field" => "ticker")
      expect(JSON.parse(warnings.fetch(0)).fetch("message")).to eq("Invalid ticker format")
      expect(warnings.join).not_to include("secret-path", "secret-token")
    end

    it "reports unexpected process errors safely and exits with status 3" do
      warnings = []
      status = StockAlertBot.execute(runner: -> { raise "secret-token" }, warning: ->(line) { warnings << line })
      expect(status).to eq(3)
      expect(JSON.parse(warnings.fetch(0))).to include("event" => "unexpected_error", "code" => "unexpected_error")
      expect(warnings.join).not_to include("secret-token")
    end

    it "includes only a known project source location for unexpected errors" do
      warnings = []
      runner = -> { Stock.new(ticker: "PETR4") }
      expect(StockAlertBot.execute(runner: runner, warning: ->(line) { warnings << line })).to eq(3)
      event = JSON.parse(warnings.fetch(0))
      expect(event).to include("file" => "lib/domain/stock.rb")
      expect(event.fetch("line")).to be_a(Integer)
      expect(event.fetch("line")).to be_positive
      expect(warnings.join).not_to include(File.expand_path("../..", __dir__))
    end

    it "omits an untrusted source location and exception text" do
      warnings = []
      runner = -> { eval('raise "secret-token"', binding, "/tmp/private-secret.rb", 1) }
      expect(StockAlertBot.execute(runner: runner, warning: ->(line) { warnings << line })).to eq(3)
      event = JSON.parse(warnings.fetch(0))
      expect(event).not_to have_key("file")
      expect(event).not_to have_key("line")
      expect(warnings.join).not_to include("secret-token", "private-secret")
    end

    it "emits timestamped JSON and exits 1 for a completed failed run" do
      stock = instance_double(Stock, ticker: "PETR4")
      result = StockConfig::Result.new(stocks: [stock], errors: [])
      allow(StockConfig).to receive(:new).and_return(instance_double(StockConfig, load: result))
      checker = double("CheckStockTarget")
      allow(checker).to receive(:call).and_raise(MarketDataTimeoutError)
      allow(CheckStockTarget).to receive(:new).and_return(checker)
      lines = []

      status = StockAlertBot.run(env: { "TELEGRAM_BOT_TOKEN" => "fake-token", "TELEGRAM_CHAT_ID" => "fake-chat", "BRAPI_TOKEN" => "fake-brapi" }, output: ->(line) { lines << line })

      events = lines.map { |line| JSON.parse(line) }
      expect(status).to eq(1)
      expect(events.map { |event| event.fetch("event") }).to eq(%w[stock_outcome summary])
      expect(events.first).to include("ticker" => "PETR4", "status" => "quote_failed", "code" => "market_data_timeout")
      expect(events).to all(include("timestamp" => match(/Z\z/)))
      expect(lines.join).not_to include("fake-token", "fake-chat", "fake-brapi")
    end

    let(:config_path) { "/tmp/stocks.yml" }
    let(:stock_config_class) { class_double(StockConfig) }
    let(:telegram_provider_class) { class_double(TelegramProvider) }
    let(:notification_service_class) { class_double(NotificationService) }
    let(:brapi_provider_class) { class_double(BrapiProvider) }
    let(:market_data_service_class) { class_double(MarketDataService) }
    let(:use_case_class) { class_double(CheckStockTarget) }
    let(:monitor_class) { class_double(MonitorStocks) }

    it "emits every entry error before processing retained stocks" do
      events = []
      first_stock = instance_double(Stock, ticker: "PETR4")
      second_stock = instance_double(Stock, ticker: "WEGE3")
      first_error = StockConfig::EntryError.new(item: 1, field: "ticker")
      second_error = StockConfig::EntryError.new(item: 2, field: "target")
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
      monitor = double("MonitorStocks")
      expect(monitor_class).to receive(:new)
        .with(check_stock_target: use_case, on_outcome: kind_of(Proc)) do |arguments|
          callback = arguments.fetch(:on_outcome)
          expect(monitor).to receive(:call).with(result.stocks).once do
            result.stocks.each do |stock|
              callback.call(MonitorStocks::Outcome.new(stock: stock, status: :below_target))
            end
            MonitorStocks::Report.new(
              checked: 2, alerted: 0, suppressed: 0, below_target: 2, failed: 0
            )
          end
          monitor
        end
      expect(use_case).not_to receive(:call)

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
        use_case_class: use_case_class,
        monitor_class: monitor_class
      )

      expect(status).to eq(1)
      expect(events.first).to eq(:configuration_loaded)
      parsed = events.drop(1).map { |channel, line| [channel, JSON.parse(line)] }
      expect(parsed.map(&:first)).to eq([:warning, :warning, :output, :output, :output])
      expect(parsed.map { |_, event| event.fetch("event") }).to eq(%w[configuration_entry_error configuration_entry_error stock_outcome stock_outcome summary])
      expect(parsed[2][1]).to include("ticker" => "PETR4", "status" => "below_target")
      expect(parsed[3][1]).to include("ticker" => "WEGE3", "status" => "below_target")
      expect(parsed.last[1]).to include("checked" => 2, "failed" => 0)
    end

    it "prints all five safe outcomes and exact completed totals" do
      stocks = %w[PETR4 VALE3 WEGE3 ITUB4 BBDC4].map do |ticker|
        instance_double(Stock, ticker: ticker)
      end
      result = StockConfig::Result.new(stocks: stocks, errors: [])
      allow(stock_config_class).to receive(:new)
        .and_return(instance_double(StockConfig, load: result))
      allow(use_case_class).to receive(:new).and_return(double("CheckStockTarget"))
      allow(telegram_provider_class).to receive(:new).and_return(double("TelegramProvider"))
      allow(notification_service_class).to receive(:new).and_return(double("NotificationService"))
      allow(brapi_provider_class).to receive(:new).and_return(double("BrapiProvider"))
      allow(market_data_service_class).to receive(:new).and_return(double("MarketDataService"))
      output_lines = []
      statuses = [:below_target, :alerted, :already_alerted, :quote_failed, :delivery_failed]
      reasons = [nil, nil, nil, "Market data request timed out", "Notification was rejected"]
      monitor = double("MonitorStocks")
      allow(monitor_class).to receive(:new) do |on_outcome:, **_|
        allow(monitor).to receive(:call).with(stocks) do
          stocks.each_with_index do |stock, index|
            on_outcome.call(
              MonitorStocks::Outcome.new(stock: stock, status: statuses[index], reason: reasons[index])
            )
          end
          MonitorStocks::Report.new(
            checked: 5, alerted: 1, suppressed: 1, below_target: 1, failed: 2
          )
        end
        monitor
      end

      status = StockAlertBot.run(
        env: { "TELEGRAM_BOT_TOKEN" => "fake-token", "TELEGRAM_CHAT_ID" => "fake-chat",
               "BRAPI_TOKEN" => "fake-brapi" },
        output: ->(line) { output_lines << line },
        stock_config_class: stock_config_class,
        telegram_provider_class: telegram_provider_class,
        notification_service_class: notification_service_class,
        brapi_provider_class: brapi_provider_class,
        market_data_service_class: market_data_service_class,
        use_case_class: use_case_class,
        monitor_class: monitor_class
      )

      expect(status).to eq(1)
      events = output_lines.map { |line| JSON.parse(line) }
      expect(events.first(5).map { |event| event.fetch("status") }).to eq(statuses.map(&:to_s))
      expect(events.last).to include("event" => "summary", "checked" => 5, "alerted" => 1, "suppressed" => 1, "below_target" => 1, "failed" => 2)
      expect(output_lines.join).not_to include("fake-token", "fake-chat", "fake-brapi")
    end

    it "keeps an earlier outcome visible without a summary after an unexpected error" do
      stock = instance_double(Stock, ticker: "PETR4")
      result = StockConfig::Result.new(stocks: [stock], errors: [])
      allow(stock_config_class).to receive(:new)
        .and_return(instance_double(StockConfig, load: result))
      allow(use_case_class).to receive(:new).and_return(double("CheckStockTarget"))
      allow(telegram_provider_class).to receive(:new).and_return(double("TelegramProvider"))
      allow(notification_service_class).to receive(:new).and_return(double("NotificationService"))
      allow(brapi_provider_class).to receive(:new).and_return(double("BrapiProvider"))
      allow(market_data_service_class).to receive(:new).and_return(double("MarketDataService"))
      output_lines = []
      monitor = double("MonitorStocks")
      allow(monitor_class).to receive(:new) do |on_outcome:, **_|
        allow(monitor).to receive(:call) do
          on_outcome.call(MonitorStocks::Outcome.new(stock: stock, status: :alerted))
          raise RuntimeError, "unexpected failure"
        end
        monitor
      end

      expect do
        StockAlertBot.run(
          env: { "TELEGRAM_BOT_TOKEN" => "fake", "TELEGRAM_CHAT_ID" => "fake",
                 "BRAPI_TOKEN" => "fake" },
          output: ->(line) { output_lines << line },
          stock_config_class: stock_config_class,
          telegram_provider_class: telegram_provider_class,
          notification_service_class: notification_service_class,
          brapi_provider_class: brapi_provider_class,
          market_data_service_class: market_data_service_class,
          use_case_class: use_case_class,
          monitor_class: monitor_class
        )
      end.to raise_error(RuntimeError, "unexpected failure")

      expect(output_lines.length).to eq(1)
      expect(JSON.parse(output_lines.first)).to include("ticker" => "PETR4", "status" => "alerted")
    end

    it "uses the real monitor to continue after a known failure" do
      first_stock = instance_double(Stock, ticker: "PETR4")
      second_stock = instance_double(Stock, ticker: "VALE3")
      stocks = [first_stock, second_stock]
      result = StockConfig::Result.new(stocks: stocks, errors: [])
      allow(StockConfig).to receive(:new)
        .and_return(instance_double(StockConfig, load: result))
      checker = double("CheckStockTarget")
      expect(checker).to receive(:call).with(first_stock).ordered.and_raise(MarketDataTimeoutError)
      expect(checker).to receive(:call).with(second_stock).ordered.and_return(:alerted)
      allow(CheckStockTarget).to receive(:new).and_return(checker)
      lines = []

      status = StockAlertBot.run(
        env: { "TELEGRAM_BOT_TOKEN" => "fake", "TELEGRAM_CHAT_ID" => "fake",
               "BRAPI_TOKEN" => "fake" },
        output: ->(line) { lines << line }
      )

      expect(status).to eq(1)
      events = lines.map { |line| JSON.parse(line) }
      expect(events[0]).to include("ticker" => "PETR4", "status" => "quote_failed", "code" => "market_data_timeout")
      expect(events[1]).to include("ticker" => "VALE3", "status" => "alerted")
      expect(events[2]).to include("event" => "summary", "checked" => 2, "failed" => 1)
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
      end.to output(/"code":"invalid_configuration"/).to_stderr

      expect(status).to eq(2)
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
