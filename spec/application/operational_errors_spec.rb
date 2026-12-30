require "spec_helper"
require_relative "../../lib/application/operational_errors"

RSpec.describe "operational error reasons" do
  it "uses each error class's safe message for construction and presentation" do
    errors = [
      MarketDataTransportError.new,
      MarketDataTimeoutError.new,
      MarketDataInvalidResponseError.new,
      UnknownTickerError.new,
      NotificationTransportError.new,
      NotificationTimeoutError.new,
      NotificationRejectedError.new,
      NotificationInvalidResponseError.new
    ]

    errors.each do |error|
      expect(error.message).to eq(error.class::SAFE_MESSAGE)
      expect(OperationalErrorReason.for(error)).to eq(error.class::SAFE_MESSAGE)
      expect(error.class::SAFE_MESSAGE).to be_frozen
    end
  end

  it "uses each HTTP error class's status formatter for construction and presentation" do
    errors = [MarketDataHttpError.new(status: 429), NotificationHttpError.new(status: 503)]

    errors.each do |error|
      safe_message = error.class.safe_message(status: error.status)
      expect(error.message).to eq(safe_message)
      expect(OperationalErrorReason.for(error)).to eq(safe_message)
      expect(error.class::SAFE_MESSAGE_PREFIX).to be_frozen
    end
  end

  it "exposes only fixed market-data messages for exact known classes" do
    errors = [
      MarketDataTransportError.new,
      MarketDataTimeoutError.new,
      MarketDataHttpError.new(status: 429),
      MarketDataInvalidResponseError.new,
      UnknownTickerError.new
    ]

    expect(errors.map { |error| OperationalErrorReason.for(error) })
      .to eq(errors.map(&:message))
  end

  it "hides arbitrary market-data messages, including subclasses of known errors" do
    errors = [
      MarketDataError.new("fake-token-secret"),
      Class.new(MarketDataError).new("fake-token-secret"),
      Class.new(MarketDataHttpError).new(status: 429)
    ]

    expect(errors.map { |error| OperationalErrorReason.for(error) })
      .to eq(["Market data failed"] * 3)
  end

  it "does not expose a replaced message on a known market-data error" do
    error = MarketDataHttpError.new(status: 429).exception("fake-token-secret")

    expect(OperationalErrorReason.for(error))
      .to eq("Market data request failed with HTTP status 429")
  end

  it "exposes only fixed notification messages for exact known classes" do
    errors = [
      NotificationTransportError.new,
      NotificationTimeoutError.new,
      NotificationHttpError.new(status: 503),
      NotificationRejectedError.new,
      NotificationInvalidResponseError.new
    ]

    expect(errors.map { |error| OperationalErrorReason.for(error) })
      .to eq(errors.map(&:message))
  end

  it "hides arbitrary notification messages, including subclasses of known errors" do
    errors = [
      NotificationError.new("fake-chat-secret"),
      Class.new(NotificationError).new("fake-chat-secret"),
      Class.new(NotificationRejectedError).new
    ]

    expect(errors.map { |error| OperationalErrorReason.for(error) })
      .to eq(["Notification failed"] * 3)
  end

  it "does not expose a replaced message on a known notification error" do
    error = NotificationRejectedError.new.exception("fake-chat-secret")

    expect(OperationalErrorReason.for(error)).to eq("Notification was rejected")
  end
end
