require "bigdecimal"
require "spec_helper"
require_relative "../../lib/domain/stock"
require_relative "../../lib/use_cases/check_stock_target"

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
    shared_examples "a target-independent stock check" do
      it "fetches the normalized ticker and notifies once when reached" do
        expect(market_data)
          .to receive(:price_for)
          .with("WEGE3")
          .once
          .and_return(reached_price)
        expect(notifier)
          .to receive(:notify)
          .with(stock, reached_price)
          .once

        use_case.call(stock)
      end

      it "fetches the normalized ticker without notifying when below target" do
        expect(market_data)
          .to receive(:price_for)
          .with("WEGE3")
          .once
          .and_return(below_target_price)
        expect(notifier).not_to receive(:notify)

        use_case.call(stock)
      end
    end

    context "with a percentage target" do
      let(:stock) do
        Stock.new(
          ticker: "WEGE3",
          purchase_price: BigDecimal("40.00"),
          target_percentage: BigDecimal("20")
        )
      end
      let(:reached_price) { BigDecimal("48.00") }
      let(:below_target_price) { BigDecimal("47.99") }

      include_examples "a target-independent stock check"
    end

    context "with an absolute target" do
      let(:stock) do
        Stock.new(
          ticker: "WEGE3",
          target_price: BigDecimal("55.00")
        )
      end
      let(:reached_price) { BigDecimal("55.00") }
      let(:below_target_price) { BigDecimal("54.99") }

      include_examples "a target-independent stock check"
    end

    it "delegates the quote decision to the stock target predicate" do
      stock = instance_double(Stock, ticker: "WEGE3")
      current_price = BigDecimal("48.00")

      expect(market_data)
        .to receive(:price_for)
        .with("WEGE3")
        .and_return(current_price)
      expect(stock)
        .to receive(:target_reached?)
        .with(current_price)
        .and_return(false)
      expect(notifier).not_to receive(:notify)

      use_case.call(stock)
    end
  end
end
