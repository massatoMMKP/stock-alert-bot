require "spec_helper"
require_relative "../../lib/domain/stock"
require_relative "../../lib/infrastructure/market_data/market_data_errors"
require_relative "../../lib/infrastructure/notifications/notification_errors"
require_relative "../../lib/use_cases/monitor_stocks"

RSpec.describe MonitorStocks do
  let(:first_stock) { Stock.new(ticker: "PETR4", target_price: 40) }
  let(:second_stock) { Stock.new(ticker: "VALE3", target_price: 60) }

  it "checks each stock once in input order and preserves outcome order" do
    checker = double("CheckStockTarget")
    expect(checker).to receive(:call).with(first_stock).ordered.once.and_return(:below_target)
    expect(checker).to receive(:call).with(second_stock).ordered.once.and_return(:alerted)

    report = described_class.new(check_stock_target: checker).call([first_stock, second_stock])

    expect(report.outcomes.map(&:stock)).to eq([first_stock, second_stock])
    expect(report.outcomes.map(&:status)).to eq([:below_target, :alerted])
  end

  it "publishes each outcome before checking the next stock" do
    events = []
    checker = double("CheckStockTarget")
    allow(checker).to receive(:call) do |stock|
      events << "check #{stock.ticker}"
      stock == first_stock ? :already_alerted : :alerted
    end
    on_outcome = ->(outcome) { events << "publish #{outcome.stock.ticker}: #{outcome.status}" }

    described_class.new(check_stock_target: checker, on_outcome: on_outcome)
      .call([first_stock, second_stock])

    expect(events).to eq([
      "check PETR4", "publish PETR4: already_alerted",
      "check VALE3", "publish VALE3: alerted"
    ])
  end

  it "classifies a market-data timeout and continues to the next stock" do
    checker = double("CheckStockTarget")
    expect(checker).to receive(:call).with(first_stock).ordered.and_raise(MarketDataTimeoutError)
    expect(checker).to receive(:call).with(second_stock).ordered.and_return(:alerted)

    report = described_class.new(check_stock_target: checker).call([first_stock, second_stock])

    expect(report.outcomes.map(&:status)).to eq([:quote_failed, :alerted])
    expect(report.outcomes.first.reason).to eq("Market data request timed out")
  end

  it "classifies a confirmed notification rejection and continues" do
    checker = double("CheckStockTarget")
    expect(checker).to receive(:call).with(first_stock).ordered.and_raise(NotificationRejectedError)
    expect(checker).to receive(:call).with(second_stock).ordered.and_return(:below_target)

    report = described_class.new(check_stock_target: checker).call([first_stock, second_stock])

    expect(report.outcomes.map(&:status)).to eq([:delivery_failed, :below_target])
    expect(report.outcomes.first.reason).to eq("Notification was rejected")
  end

  [MarketDataError, NotificationError].each do |error_class|
    it "does not expose arbitrary #{error_class} messages" do
      checker = double("CheckStockTarget")
      allow(checker).to receive(:call).and_raise(error_class, "fake-token-secret")

      outcome = described_class.new(check_stock_target: checker).call([first_stock]).outcomes.first

      expect(outcome.reason).not_to include("fake-token-secret")
      expect(outcome.reason).not_to be_empty
    end
  end

  it "uses a generic reason for an unrecognized error subclass" do
    custom_error = Class.new(NotificationError)
    checker = double("CheckStockTarget")
    allow(checker).to receive(:call).and_raise(custom_error, "fake-chat-secret")

    outcome = described_class.new(check_stock_target: checker).call([first_stock]).outcomes.first

    expect(outcome.status).to eq(:delivery_failed)
    expect(outcome.reason).to eq("Notification failed")
  end

  [RuntimeError, NoMethodError].each do |error_class|
    it "propagates #{error_class} and stops later checks" do
      checker = double("CheckStockTarget")
      expect(checker).to receive(:call).with(first_stock).and_raise(error_class)
      expect(checker).not_to receive(:call).with(second_stock)

      expect do
        described_class.new(check_stock_target: checker).call([first_stock, second_stock])
      end.to raise_error(error_class)
    end
  end

  it "rejects an unknown success status" do
    checker = double("CheckStockTarget", call: :bogus)

    expect do
      described_class.new(check_stock_target: checker).call([first_stock])
    end.to raise_error(ArgumentError, /bogus/)
  end

  [MarketDataError, NotificationError].each do |error_class|
    it "does not classify a #{error_class} from the callback as a stock failure" do
      checker = double("CheckStockTarget")
      expect(checker).to receive(:call).with(first_stock).and_return(:alerted)
      expect(checker).not_to receive(:call).with(second_stock)
      callback = ->(_outcome) { raise error_class, "callback failed" }

      expect do
        described_class.new(check_stock_target: checker, on_outcome: callback)
          .call([first_stock, second_stock])
      end.to raise_error(error_class, "callback failed")
    end
  end
end
