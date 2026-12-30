require_relative "../../application/operational_errors"

class NotificationService
  MAX_RETRY_DELAY = 10

  def initialize(provider:, sleeper: Kernel)
    @provider = provider
    @sleeper = sleeper
  end

  def notify(stock, current_price)
    message = "#{stock.ticker} atingiu R$ #{format('%.2f', current_price)}"

    deliver(message)
  end

  private

  def deliver(message)
    @provider.send_message(message)
  rescue NotificationRejectedError => error
    delay = error.retry_after
    raise unless delay.is_a?(Numeric) && delay.finite? && delay >= 0 && delay <= MAX_RETRY_DELAY

    @sleeper.sleep(delay)
    @provider.send_message(message)
  end
end
