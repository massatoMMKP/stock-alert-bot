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
end
