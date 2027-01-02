class MarketDataError < StandardError; end

class MarketDataTransportError < MarketDataError
  SAFE_MESSAGE = "Market data transport failed".freeze

  def initialize
    super(self.class::SAFE_MESSAGE)
  end
end

class MarketDataTimeoutError < MarketDataTransportError
  SAFE_MESSAGE = "Market data request timed out".freeze
end

class MarketDataHttpError < MarketDataError
  SAFE_MESSAGE_PREFIX = "Market data request failed with HTTP status".freeze

  attr_reader :status, :retry_after

  def self.safe_message(status:)
    "#{SAFE_MESSAGE_PREFIX} #{status}"
  end

  def initialize(status:, retry_after: nil)
    @status = Integer(status, exception: false)
    @retry_after = Integer(retry_after, exception: false)
    super(self.class.safe_message(status: @status))
  end
end

class MarketDataInvalidResponseError < MarketDataError
  SAFE_MESSAGE = "Market data response was invalid".freeze

  def initialize
    super(SAFE_MESSAGE)
  end
end

class UnknownTickerError < MarketDataError
  SAFE_MESSAGE = "Market data ticker was not found".freeze

  def initialize
    super(SAFE_MESSAGE)
  end
end

class NotificationError < StandardError; end

class NotificationTransportError < NotificationError
  SAFE_MESSAGE = "Notification transport failed".freeze

  def initialize
    super(self.class::SAFE_MESSAGE)
  end
end

class NotificationTimeoutError < NotificationTransportError
  SAFE_MESSAGE = "Notification request timed out".freeze
end

class NotificationHttpError < NotificationError
  SAFE_MESSAGE_PREFIX = "Notification request failed with HTTP status".freeze

  attr_reader :status

  def self.safe_message(status:)
    "#{SAFE_MESSAGE_PREFIX} #{status}"
  end

  def initialize(status:)
    @status = Integer(status, exception: false)
    super(self.class.safe_message(status: @status))
  end
end

class NotificationRejectedError < NotificationError
  SAFE_MESSAGE = "Notification was rejected".freeze

  attr_reader :retry_after

  def initialize(retry_after: nil)
    @retry_after = Integer(retry_after, exception: false)
    super(SAFE_MESSAGE)
  end
end

class NotificationInvalidResponseError < NotificationError
  SAFE_MESSAGE = "Notification response was invalid".freeze

  def initialize
    super(SAFE_MESSAGE)
  end
end

module OperationalErrorReason
  CODES = {
    MarketDataTransportError => "market_data_transport",
    MarketDataTimeoutError => "market_data_timeout",
    MarketDataHttpError => "market_data_http",
    MarketDataInvalidResponseError => "market_data_invalid_response",
    UnknownTickerError => "unknown_ticker",
    NotificationTransportError => "notification_transport",
    NotificationTimeoutError => "notification_timeout",
    NotificationHttpError => "notification_http",
    NotificationRejectedError => "notification_rejected",
    NotificationInvalidResponseError => "notification_invalid_response"
  }.freeze

  def self.code_for(error)
    CODES.fetch(error.class) do
      case error
      when MarketDataError then "market_data_error"
      when NotificationError then "notification_error"
      else raise ArgumentError, "Unsupported operational error"
      end
    end
  end

  MARKET_REASONS = {
    MarketDataTransportError => MarketDataTransportError::SAFE_MESSAGE,
    MarketDataTimeoutError => MarketDataTimeoutError::SAFE_MESSAGE,
    MarketDataInvalidResponseError => MarketDataInvalidResponseError::SAFE_MESSAGE,
    UnknownTickerError => UnknownTickerError::SAFE_MESSAGE
  }.freeze
  NOTIFICATION_REASONS = {
    NotificationTransportError => NotificationTransportError::SAFE_MESSAGE,
    NotificationTimeoutError => NotificationTimeoutError::SAFE_MESSAGE,
    NotificationRejectedError => NotificationRejectedError::SAFE_MESSAGE,
    NotificationInvalidResponseError => NotificationInvalidResponseError::SAFE_MESSAGE
  }.freeze

  def self.for(error)
    case error
    when MarketDataError
      return MarketDataHttpError.safe_message(status: error.status) if error.class == MarketDataHttpError

      MARKET_REASONS.fetch(error.class, "Market data failed")
    when NotificationError
      return NotificationHttpError.safe_message(status: error.status) if error.class == NotificationHttpError

      NOTIFICATION_REASONS.fetch(error.class, "Notification failed")
    else
      raise ArgumentError, "Unsupported operational error"
    end
  end
end
