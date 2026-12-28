require "spec_helper"
require "net/http"
require "uri"
require_relative "../../../lib/infrastructure/http/net_http_client"

RSpec.describe NetHttpClient do
  subject(:client) do
    described_class.new(http_class: http_class)
  end

  let(:http_class) { class_double(Net::HTTP) }
  let(:connection) { double("HTTP Connection") }
  let(:response) { double("HTTP Response") }

  before do
    allow(http_class).to receive(:new).and_return(connection)
    allow(connection).to receive(:use_ssl=)
    allow(connection).to receive(:open_timeout=)
    allow(connection).to receive(:write_timeout=)
    allow(connection).to receive(:read_timeout=)
    allow(connection).to receive(:max_retries=)
  end

  describe "#get" do
    it "configures a finite HTTPS connection and submits a GET request" do
      uri = URI("https://example.test/quotes?ticker=PETR4")

      expect(http_class)
        .to receive(:new)
        .with("example.test", 443)
        .and_return(connection)
      expect(connection).to receive(:use_ssl=).with(true)
      expect(connection).to receive(:open_timeout=).with(5)
      expect(connection).to receive(:write_timeout=).with(5)
      expect(connection).to receive(:read_timeout=).with(10)
      expect(connection).to receive(:max_retries=).with(0)
      expect(connection).to receive(:request) do |request|
        expect(request).to be_a(Net::HTTP::Get)
        expect(request.path).to eq("/quotes?ticker=PETR4")
        expect(request["Authorization"]).to eq("Bearer fake-token")
        response
      end

      expect(
        client.get(uri, headers: { "Authorization" => "Bearer fake-token" })
      ).to be(response)
    end
  end

  describe "#post_form" do
    it "configures a finite HTTP connection and submits form data" do
      uri = URI("http://example.test/send")

      expect(http_class)
        .to receive(:new)
        .with("example.test", 80)
        .and_return(connection)
      expect(connection).to receive(:use_ssl=).with(false)
      expect(connection).to receive(:open_timeout=).with(5)
      expect(connection).to receive(:write_timeout=).with(5)
      expect(connection).to receive(:read_timeout=).with(10)
      expect(connection).to receive(:max_retries=).with(0)
      expect(connection).to receive(:request) do |request|
        expect(request).to be_a(Net::HTTP::Post)
        expect(request.path).to eq("/send")
        expect(request["content-type"]).to eq(
          "application/x-www-form-urlencoded"
        )
        expect(request.body).to eq("chat_id=123&text=hello+world")
        response
      end

      expect(
        client.post_form(
          uri,
          form: { "chat_id" => "123", "text" => "hello world" }
        )
      ).to be(response)
    end
  end

  it "applies injected timeout values without changing HTTP class defaults" do
    custom_client = described_class.new(
      http_class: http_class,
      open_timeout: 1,
      write_timeout: 2,
      read_timeout: 3
    )
    uri = URI("https://example.test/health")

    expect(http_class).not_to receive(:default_configuration)
    expect(connection).to receive(:use_ssl=).with(true)
    expect(connection).to receive(:open_timeout=).with(1)
    expect(connection).to receive(:write_timeout=).with(2)
    expect(connection).to receive(:read_timeout=).with(3)
    expect(connection).to receive(:max_retries=).with(0)
    expect(connection).to receive(:request).and_return(response)

    expect(custom_client.get(uri)).to be(response)
  end
end
