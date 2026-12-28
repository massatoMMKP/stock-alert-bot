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

class StockNotFoundError < MarketDataError; end
