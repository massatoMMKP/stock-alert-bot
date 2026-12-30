require_relative "../../application/operational_errors"

class MarketDataService
  RETRYABLE_HTTP_STATUSES = [500, 502, 503, 504].freeze
  TRANSIENT_DELAY = 1
  MAX_PROVIDER_DELAY = 10

  def initialize(provider:, sleeper: Kernel)
    @provider = provider
    @sleeper = sleeper
  end

  def price_for(ticker)
    @provider.price_for(ticker)
  rescue MarketDataTransportError, MarketDataHttpError => error
    delay = retry_delay(error)
    raise unless delay

    @sleeper.sleep(delay)
    @provider.price_for(ticker)
  end

  private

  def retry_delay(error)
    return TRANSIENT_DELAY if error.is_a?(MarketDataTransportError)
    return TRANSIENT_DELAY if RETRYABLE_HTTP_STATUSES.include?(error.status)

    delay = error.retry_after
    return nil unless error.status == 429 && delay.is_a?(Numeric)
    return nil unless delay.finite? && delay >= 0 && delay <= MAX_PROVIDER_DELAY

    delay
  end
end
