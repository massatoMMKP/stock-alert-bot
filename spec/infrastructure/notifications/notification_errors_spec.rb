require "spec_helper"
require_relative "../../../lib/infrastructure/notifications/notification_errors"

RSpec.describe "notification errors" do
  it "exposes provider-independent transport and response categories" do
    expect(NotificationTransportError.superclass).to be(NotificationError)
    expect(NotificationTimeoutError.superclass).to be(NotificationTransportError)
    expect(NotificationHttpError.superclass).to be(NotificationError)
    expect(NotificationRejectedError.superclass).to be(NotificationError)
    expect(NotificationInvalidResponseError.superclass).to be(NotificationError)
  end

  it "stores HTTP status as structured data" do
    error = NotificationHttpError.new(status: "503")

    expect(error.status).to eq(503)
    expect(error.message).to eq(
      "Notification request failed with HTTP status 503"
    )
  end

  it "stores only an optional structured rejection delay" do
    error = NotificationRejectedError.new(retry_after: "4")

    expect(error.retry_after).to eq(4)
    expect(error.message).to eq("Notification was rejected")
  end

  it "uses fixed credential-safe messages" do
    errors = [
      NotificationTransportError.new,
      NotificationTimeoutError.new,
      NotificationRejectedError.new,
      NotificationInvalidResponseError.new
    ]

    expect(errors.map(&:message)).to eq(
      [
        "Notification transport failed",
        "Notification request timed out",
        "Notification was rejected",
        "Notification response was invalid"
      ]
    )
    expect(errors.map(&:message).join).not_to include("fake-token", "123456")
  end
end
