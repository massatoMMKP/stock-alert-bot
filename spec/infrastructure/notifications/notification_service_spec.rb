require "spec_helper"
require_relative "../../../lib/infrastructure/notifications/notification_errors"
require_relative "../../../lib/infrastructure/notifications/notification_service"

RSpec.describe NotificationService do
  subject(:notification_service) do
    described_class.new(provider: provider, sleeper: sleeper)
  end

  let(:provider) { double("NotificationProvider") }
  let(:sleeper) { double("Sleeper") }

  let(:stock) do
    double("Stock", ticker: "PETR4")
  end

  describe "#notify" do
    it "delegates the formatted message to the provider" do
      expect(provider)
        .to receive(:send_message)
        .with("PETR4 atingiu R$ 56.00")

      notification_service.notify(stock, 56.00)
    end

    it "does not sleep after one successful send" do
      allow(provider).to receive(:send_message)
      expect(sleeper).not_to receive(:sleep)

      notification_service.notify(stock, 56.00)
      expect(provider).to have_received(:send_message).once
    end

    [0, 3, 10].each do |delay|
      it "retries the identical message once after a #{delay}-second rejection" do
        allow(provider).to receive(:send_message).and_invoke(
          ->(*) { raise NotificationRejectedError.new(retry_after: delay) },
          ->(*) { nil }
        )
        expect(sleeper).to receive(:sleep).with(delay).once

        notification_service.notify(stock, 56.00)
        expect(provider).to have_received(:send_message)
          .with("PETR4 atingiu R$ 56.00").twice
      end
    end

    [nil, -1, 11, "bad"].each do |delay|
      it "does not retry a rejection with unusable #{delay.inspect} delay" do
        failure = NotificationRejectedError.new(retry_after: delay)
        allow(provider).to receive(:send_message).and_raise(failure)
        expect(sleeper).not_to receive(:sleep)

        expect { notification_service.notify(stock, 56.00) }.to raise_error(failure)
        expect(provider).to have_received(:send_message).once
      end
    end

    [NotificationTimeoutError, NotificationTransportError, NotificationHttpError,
     NotificationInvalidResponseError, NoMethodError].each do |error_class|
      it "does not retry ambiguous #{error_class}" do
        failure = error_class == NotificationHttpError ? error_class.new(status: 500) : error_class.new
        allow(provider).to receive(:send_message).and_raise(failure)
        expect(sleeper).not_to receive(:sleep)

        expect { notification_service.notify(stock, 56.00) }.to raise_error(failure)
        expect(provider).to have_received(:send_message).once
      end
    end

    [NotificationRejectedError.new(retry_after: 2), NotificationTimeoutError.new].each do |failure|
      it "propagates second #{failure.class} without a third send" do
        allow(provider).to receive(:send_message).and_invoke(
          ->(*) { raise NotificationRejectedError.new(retry_after: 1) },
          ->(*) { raise failure }
        )
        expect(sleeper).to receive(:sleep).with(1).once

        expect { notification_service.notify(stock, 56.00) }.to raise_error(failure)
        expect(provider).to have_received(:send_message).twice
      end
    end
  end
end
