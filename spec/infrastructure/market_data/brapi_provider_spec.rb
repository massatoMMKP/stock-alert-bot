require "spec_helper"
require "json"
require "net/http"
require "uri"
require_relative "../../../lib/infrastructure/market_data/brapi_provider"

RSpec.describe BrapiProvider do
  subject(:provider) do
    described_class.new(http_client: http_client, token: token)
  end

  let(:http_client) { double("HTTP Client") }
  let(:token) { "fake-secret-token" }
  let(:body) do
    { results: [{ symbol: "PETR4", regularMarketPrice: 56.0 }] }.to_json
  end
  let(:response) { double("Response", code: "200", body: body) }

  before do
    allow(http_client).to receive(:get).and_return(response)
  end

  def expect_safe_error(error_class, status: nil, retry_after: nil)
    expect { provider.price_for("PETR4") }.to raise_error(error_class) do |error|
      expect(error.status).to eq(status) if error.respond_to?(:status)
      expect(error.retry_after).to eq(retry_after) if error.respond_to?(:retry_after)
      expect(error.message).not_to include("fake-secret-token", "PETR4", "raw-secret-body")
      expect(error.cause).to be_nil
    end
  end

  it "returns the price through the finite transport with a bearer header" do
    expect(http_client).to receive(:get).with(
      URI("https://brapi.dev/api/quote/PETR4"),
      headers: { "Authorization" => "Bearer fake-secret-token" }
    ).and_return(response)

    expect(provider.price_for("PETR4")).to eq(56.0)
  end

  context "without a token" do
    let(:token) { nil }

    it "sends an empty header set" do
      expect(http_client).to receive(:get).with(
        URI("https://brapi.dev/api/quote/PETR4"), headers: {}
      ).and_return(response)

      expect(provider.price_for("PETR4")).to eq(56.0)
    end
  end

  [Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout].each do |timeout_class|
    it "translates #{timeout_class} without exposing its message" do
      allow(http_client).to receive(:get).and_raise(
        timeout_class, "fake-secret-token raw-secret-body"
      )

      expect_safe_error(MarketDataTimeoutError)
    end
  end

  [SocketError, EOFError, IOError, Errno::ECONNRESET, OpenSSL::SSL::SSLError].each do |failure_class|
    it "translates #{failure_class} without exposing its message" do
      allow(http_client).to receive(:get).and_raise(
        failure_class, "fake-secret-token raw-secret-body"
      )

      expect_safe_error(MarketDataTransportError)
    end
  end

  it "normalizes a malformed HTTP response without leaking the received line" do
    allow(http_client).to receive(:get).and_raise(
      Net::HTTPBadResponse, "fake-secret-token PETR4 raw-secret-body"
    )

    expect { provider.price_for("PETR4") }.to raise_error(MarketDataInvalidResponseError) do |error|
      expect(error.message).to eq("Market data response was invalid")
      expect(error.cause).to be_nil
    end
    expect(http_client).to have_received(:get).once
  end

  it "exposes a numeric HTTP status without copying the response body" do
    allow(response).to receive(:code).and_return("401")
    allow(response).to receive(:body).and_return("raw-secret-body")

    expect_safe_error(MarketDataHttpError, status: 401)
  end

  it "extracts an integer Retry-After only for HTTP 429" do
    allow(response).to receive(:code).and_return("429")
    allow(response).to receive(:[]).with("Retry-After").and_return("3")

    expect_safe_error(MarketDataHttpError, status: 429, retry_after: 3)
  end

  ["-1", "1.5", "tomorrow", nil].each do |value|
    it "does not expose unusable Retry-After #{value.inspect}" do
      allow(response).to receive(:code).and_return("429")
      allow(response).to receive(:[]).with("Retry-After").and_return(value)

      expect_safe_error(MarketDataHttpError, status: 429)
    end
  end

  [nil, "no-status", "200.5"].each do |code|
    it "rejects malformed HTTP status #{code.inspect}" do
      allow(response).to receive(:code).and_return(code)

      expect_safe_error(MarketDataInvalidResponseError)
    end
  end

  ["raw-secret-body", "{}", '{"results":null}', '{"results":{}}',
   '{"results":[null]}', '{"results":[{"symbol":"PETR4"}]}',
   '{"results":[{"regularMarketPrice":"56"}]}',
   '{"results":[{"regularMarketPrice":null}]}'].each do |payload|
    it "rejects invalid quote content #{payload.inspect}" do
      allow(response).to receive(:body).and_return(payload)

      expect_safe_error(MarketDataInvalidResponseError)
    end
  end

  it "rejects a non-finite numeric price" do
    allow(response).to receive(:body).and_return(
      '{"results":[{"regularMarketPrice":1e9999}]}'
    )

    expect_safe_error(MarketDataInvalidResponseError)
  end

  it "distinguishes an empty results array as an unknown ticker" do
    allow(response).to receive(:body).and_return('{"results":[]}')

    expect_safe_error(UnknownTickerError)
  end

  it "lets unexpected programmer errors propagate" do
    failure = NoMethodError.new("programmer error")
    allow(http_client).to receive(:get).and_raise(failure)

    expect { provider.price_for("PETR4") }.to raise_error do |error|
      expect(error).to be(failure)
    end
  end
end
