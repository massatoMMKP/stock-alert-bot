class MarketDataError < StandardError; end

class MarketDataTransportError < MarketDataError
  def initialize
    super(error_message)
  end

  private

  def error_message
    "Market data transport failed"
  end
end

class MarketDataTimeoutError < MarketDataTransportError
  private

  def error_message
    "Market data request timed out"
  end
end

class MarketDataHttpError < MarketDataError
  attr_reader :status, :retry_after

  def initialize(status:, retry_after: nil)
    @status = Integer(status, exception: false)
    @retry_after = Integer(retry_after, exception: false)
    super("Market data request failed with HTTP status #{@status}")
  end
end

class MarketDataInvalidResponseError < MarketDataError
  def initialize
    super("Market data response was invalid")
  end
end

class UnknownTickerError < MarketDataError
  def initialize
    super("Market data ticker was not found")
  end
end

class NotificationError < StandardError; end

class NotificationTransportError < NotificationError
  def initialize
    super(error_message)
  end

  private

  def error_message
    "Notification transport failed"
  end
end

class NotificationTimeoutError < NotificationTransportError
  private

  def error_message
    "Notification request timed out"
  end
end

class NotificationHttpError < NotificationError
  attr_reader :status

  def initialize(status:)
    @status = Integer(status, exception: false)
    super("Notification request failed with HTTP status #{@status}")
  end
end

class NotificationRejectedError < NotificationError
  attr_reader :retry_after

  def initialize(retry_after: nil)
    @retry_after = Integer(retry_after, exception: false)
    super("Notification was rejected")
  end
end

class NotificationInvalidResponseError < NotificationError
  def initialize
    super("Notification response was invalid")
  end
end

module OperationalErrorReason
  MARKET_REASONS = {
    MarketDataTransportError => "Market data transport failed",
    MarketDataTimeoutError => "Market data request timed out",
    MarketDataInvalidResponseError => "Market data response was invalid",
    UnknownTickerError => "Market data ticker was not found"
  }.freeze
  NOTIFICATION_REASONS = {
    NotificationTransportError => "Notification transport failed",
    NotificationTimeoutError => "Notification request timed out",
    NotificationRejectedError => "Notification was rejected",
    NotificationInvalidResponseError => "Notification response was invalid"
  }.freeze

  def self.for(error)
    case error
    when MarketDataError
      return "Market data request failed with HTTP status #{error.status}" if error.class == MarketDataHttpError

      MARKET_REASONS.fetch(error.class, "Market data failed")
    when NotificationError
      return "Notification request failed with HTTP status #{error.status}" if error.class == NotificationHttpError

      NOTIFICATION_REASONS.fetch(error.class, "Notification failed")
    else
      raise ArgumentError, "Unsupported operational error"
    end
  end
end
