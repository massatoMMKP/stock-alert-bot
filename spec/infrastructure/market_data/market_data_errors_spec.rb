require "spec_helper"
require_relative "../../../lib/infrastructure/market_data/market_data_errors"

RSpec.describe "market-data errors" do
  it "exposes provider-independent transport and response categories" do
    expect(MarketDataTransportError.superclass).to be(MarketDataError)
    expect(MarketDataTimeoutError.superclass).to be(MarketDataTransportError)
    expect(MarketDataHttpError.superclass).to be(MarketDataError)
    expect(MarketDataInvalidResponseError.superclass).to be(MarketDataError)
    expect(UnknownTickerError.superclass).to be(MarketDataError)
  end

  it "stores HTTP status and retry delay as structured data" do
    error = MarketDataHttpError.new(status: "429", retry_after: "3")

    expect(error.status).to eq(429)
    expect(error.retry_after).to eq(3)
    expect(error.message).to eq("Market data request failed with HTTP status 429")
  end

  it "uses fixed credential-safe messages" do
    errors = [
      MarketDataTransportError.new,
      MarketDataTimeoutError.new,
      MarketDataInvalidResponseError.new,
      UnknownTickerError.new
    ]

    expect(errors.map(&:message)).to eq(
      [
        "Market data transport failed",
        "Market data request timed out",
        "Market data response was invalid",
        "Market data ticker was not found"
      ]
    )
    expect(errors.map(&:message).join).not_to include("fake-token")
  end

  it "preserves the former stock-not-found class during adapter migration" do
    expect(StockNotFoundError.superclass).to be(MarketDataError)
  end
end
