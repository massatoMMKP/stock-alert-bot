require "spec_helper"
require_relative "../../lib/application/operational_errors"

RSpec.describe "operational error reasons" do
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
