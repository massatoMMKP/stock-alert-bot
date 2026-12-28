require "spec_helper"
require "net/http"
require "openssl"
require "uri"
require_relative "../../../lib/infrastructure/notifications/telegram_provider"
require_relative "../../../lib/infrastructure/notifications/notification_errors"

RSpec.describe TelegramProvider do
  subject(:provider) do
    described_class.new(token: "fake-token", chat_id: "123456", http_client: http_client)
  end

  let(:http_client) { double("HTTP Client") }
  let(:response) { double("Response", code: "200", body: '{"ok":true}') }

  before do
    allow(http_client).to receive(:post_form).and_return(response)
  end

  def expect_safe_error(error_class, status: nil, retry_after: nil)
    expect { provider.send_message("PETR4 atingiu R$ 56.00") }.to raise_error(error_class) do |error|
      expect(error.status).to eq(status) if error.respond_to?(:status)
      expect(error.retry_after).to eq(retry_after) if error.respond_to?(:retry_after)
      expect(error.message).not_to include("fake-token", "123456", "raw-secret-body")
      expect(error.cause).to be_nil
    end
  end

  it "submits the exact destination and message through finite transport" do
    expect(http_client).to receive(:post_form).with(
      URI("https://api.telegram.org/botfake-token/sendMessage"),
      form: { "chat_id" => "123456", "text" => "PETR4 atingiu R$ 56.00" }
    ).and_return(response)

    expect(provider.send_message("PETR4 atingiu R$ 56.00")).to be_nil
  end

  [Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout].each do |failure_class|
    it "normalizes #{failure_class} without its raw message" do
      allow(http_client).to receive(:post_form).and_raise(
        failure_class, "fake-token 123456 raw-secret-body"
      )
      expect_safe_error(NotificationTimeoutError)
    end
  end

  [SocketError, EOFError, IOError, Errno::ECONNRESET, OpenSSL::SSL::SSLError].each do |failure_class|
    it "normalizes #{failure_class} without its raw message" do
      allow(http_client).to receive(:post_form).and_raise(
        failure_class, "fake-token 123456 raw-secret-body"
      )
      expect_safe_error(NotificationTransportError)
    end
  end

  it "normalizes a malformed HTTP response without leaking the received line" do
    allow(http_client).to receive(:post_form).and_raise(
      Net::HTTPBadResponse, "fake-token 123456 raw-secret-body"
    )

    expect { provider.send_message("PETR4 atingiu R$ 56.00") }
      .to raise_error(NotificationInvalidResponseError) do |error|
        expect(error.message).to eq("Notification response was invalid")
        expect(error.cause).to be_nil
      end
    expect(http_client).to have_received(:post_form).once
  end

  it "reports a generic non-200 status without reading an arbitrary body" do
    allow(response).to receive(:code).and_return("500")
    allow(response).to receive(:body).and_return("raw-secret-body")
    expect_safe_error(NotificationHttpError, status: 500)
  end

  [nil, "bad", "200.5"].each do |code|
    it "rejects malformed HTTP status #{code.inspect}" do
      allow(response).to receive(:code).and_return(code)
      expect_safe_error(NotificationInvalidResponseError)
    end
  end

  ["raw-secret-body", "{}", "[]", '{"ok":null}', '{"ok":"false"}'].each do |body|
    it "rejects malformed success content #{body.inspect}" do
      allow(response).to receive(:body).and_return(body)
      expect_safe_error(NotificationInvalidResponseError)
    end
  end

  it "reports generic HTTP 200 rejection without retry metadata" do
    allow(response).to receive(:body).and_return('{"ok":false}')
    expect_safe_error(NotificationRejectedError)
  end

  [["200", 3], ["429", 3], ["429", 0]].each do |status, delay|
    it "carries a #{delay}-second structured rejection from HTTP #{status}" do
      allow(response).to receive(:code).and_return(status)
      allow(response).to receive(:body).and_return(
        %({"ok":false,"error_code":429,"parameters":{"retry_after":#{delay}}})
      )
      expect_safe_error(NotificationRejectedError, retry_after: delay)
    end
  end

  ['{"ok":false,"error_code":429}',
   '{"ok":false,"error_code":429,"parameters":{"retry_after":-1}}',
   '{"ok":false,"error_code":429,"parameters":{"retry_after":"3"}}',
   '{"ok":false,"error_code":400,"parameters":{"retry_after":3}}'].each do |body|
    it "does not authorize retry from incomplete or invalid metadata #{body.inspect}" do
      allow(response).to receive(:body).and_return(body)
      expect_safe_error(NotificationRejectedError)
    end
  end

  it "treats a non-200 generic rejection as an HTTP error" do
    allow(response).to receive(:code).and_return("429")
    allow(response).to receive(:body).and_return('{"ok":false}')
    expect_safe_error(NotificationHttpError, status: 429)
  end

  it "does not mask unexpected programmer errors" do
    failure = NoMethodError.new("programmer error")
    allow(http_client).to receive(:post_form).and_raise(failure)
    expect { provider.send_message("test") }.to raise_error do |error|
      expect(error).to be(failure)
    end
  end
end
