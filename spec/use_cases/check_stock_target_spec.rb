require "bigdecimal"
require "spec_helper"
require_relative "../../lib/domain/stock"
require_relative "../../lib/use_cases/check_stock_target"
require_relative "../../lib/infrastructure/market_data/market_data_errors"
require_relative "../../lib/infrastructure/notifications/notification_errors"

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

        expect(use_case.call(stock)).to eq(:alerted)
      end

      it "fetches the normalized ticker without notifying when below target" do
        expect(market_data)
          .to receive(:price_for)
          .with("WEGE3")
          .once
          .and_return(below_target_price)
        expect(notifier).not_to receive(:notify)

        expect(use_case.call(stock)).to eq(:below_target)
      end

      it "suppresses a reached target only when the injected decision says so" do
        suppression = double("AlertSuppression")
        allow(market_data).to receive(:price_for).with("WEGE3").and_return(reached_price)
        expect(suppression).to receive(:call).with(stock).once.and_return(true)
        expect(notifier).not_to receive(:notify)

        result = described_class.new(
          market_data: market_data,
          notifier: notifier,
          alert_suppression: suppression
        ).call(stock)

        expect(result).to eq(:already_alerted)
      end

      it "does not consult suppression below target" do
        suppression = double("AlertSuppression")
        allow(market_data).to receive(:price_for).with("WEGE3").and_return(below_target_price)
        expect(suppression).not_to receive(:call)
        expect(notifier).not_to receive(:notify)

        result = described_class.new(
          market_data: market_data,
          notifier: notifier,
          alert_suppression: suppression
        ).call(stock)

        expect(result).to eq(:below_target)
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

      expect(use_case.call(stock)).to eq(:below_target)
    end

    it "propagates market data failures" do
      stock = instance_double(Stock, ticker: "WEGE3")
      allow(market_data).to receive(:price_for).and_raise(MarketDataTimeoutError)

      expect { use_case.call(stock) }.to raise_error(MarketDataTimeoutError)
    end

    it "propagates notification failures" do
      stock = instance_double(Stock, ticker: "WEGE3", target_reached?: true)
      allow(market_data).to receive(:price_for).and_return(BigDecimal("48.00"))
      allow(notifier).to receive(:notify).and_raise(NotificationRejectedError)

      expect { use_case.call(stock) }.to raise_error(NotificationRejectedError)
    end
  end
end
