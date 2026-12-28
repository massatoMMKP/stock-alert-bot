require "spec_helper"
require_relative "../../../lib/infrastructure/market_data/market_data_errors"
require_relative "../../../lib/infrastructure/market_data/market_data_service"

RSpec.describe MarketDataService do
  subject(:market_data_service) do
    described_class.new(provider: provider, sleeper: sleeper)
  end

  let(:provider) { double("MarketDataProvider") }
  let(:sleeper) { double("Sleeper") }

  describe "#price_for" do
    it "delegates the stock price lookup to the provider" do
      expect(provider)
        .to receive(:price_for)
        .with("PETR4")
        .and_return(56.00)

      expect(market_data_service.price_for("PETR4")).to eq(56.00)
    end

    it "does not sleep after a successful first attempt" do
      allow(provider).to receive(:price_for).and_return(56.0)
      expect(sleeper).not_to receive(:sleep)

      expect(market_data_service.price_for("PETR4")).to eq(56.0)
      expect(provider).to have_received(:price_for).once
    end

    [MarketDataTransportError, MarketDataTimeoutError].each do |error_class|
      it "retries #{error_class} once after one second" do
        allow(provider).to receive(:price_for).and_raise(error_class).once
        allow(provider).to receive(:price_for).and_return(56.0)
        expect(sleeper).to receive(:sleep).with(1).once

        expect(market_data_service.price_for("PETR4")).to eq(56.0)
        expect(provider).to have_received(:price_for).twice
      end
    end

    [500, 502, 503, 504].each do |status|
      it "retries HTTP #{status} once after one second" do
        allow(provider).to receive(:price_for).and_raise(MarketDataHttpError.new(status: status)).once
        allow(provider).to receive(:price_for).and_return(56.0)
        expect(sleeper).to receive(:sleep).with(1).once

        expect(market_data_service.price_for("PETR4")).to eq(56.0)
        expect(provider).to have_received(:price_for).twice
      end
    end

    [0, 3, 10].each do |delay|
      it "retries HTTP 429 once with a #{delay}-second hint" do
        allow(provider).to receive(:price_for).and_raise(
          MarketDataHttpError.new(status: 429, retry_after: delay)
        ).once
        allow(provider).to receive(:price_for).and_return(56.0)
        expect(sleeper).to receive(:sleep).with(delay).once

        expect(market_data_service.price_for("PETR4")).to eq(56.0)
        expect(provider).to have_received(:price_for).twice
      end
    end

    [nil, -1, 11, "bad"].each do |delay|
      it "does not retry HTTP 429 with an unusable #{delay.inspect} hint" do
        failure = MarketDataHttpError.new(status: 429, retry_after: delay)
        allow(provider).to receive(:price_for).and_raise(failure)
        expect(sleeper).not_to receive(:sleep)

        expect { market_data_service.price_for("PETR4") }.to raise_error(failure)
        expect(provider).to have_received(:price_for).once
      end
    end

    [400, 401, 403, 404, 418, 501].each do |status|
      it "does not retry HTTP #{status}" do
        failure = MarketDataHttpError.new(status: status)
        allow(provider).to receive(:price_for).and_raise(failure)
        expect(sleeper).not_to receive(:sleep)

        expect { market_data_service.price_for("PETR4") }.to raise_error(failure)
        expect(provider).to have_received(:price_for).once
      end
    end

    [UnknownTickerError, MarketDataInvalidResponseError, NoMethodError].each do |error_class|
      it "does not retry #{error_class}" do
        failure = error_class.new
        allow(provider).to receive(:price_for).and_raise(failure)
        expect(sleeper).not_to receive(:sleep)

        expect { market_data_service.price_for("PETR4") }.to raise_error(failure)
        expect(provider).to have_received(:price_for).once
      end
    end

    it "propagates a second failure without a third attempt" do
      failure = MarketDataTimeoutError.new
      allow(provider).to receive(:price_for).and_raise(MarketDataTransportError).once
      allow(provider).to receive(:price_for).and_raise(failure)
      expect(sleeper).to receive(:sleep).with(1).once

      expect { market_data_service.price_for("PETR4") }.to raise_error(failure)
      expect(provider).to have_received(:price_for).twice
    end
  end
end
