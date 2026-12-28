require_relative "../infrastructure/market_data/market_data_errors"
require_relative "../infrastructure/notifications/notification_errors"

class MonitorStocks
  Outcome = Struct.new(:stock, :status, :reason, keyword_init: true)
  Report = Struct.new(:outcomes, keyword_init: true)
  SUCCESS_STATUSES = [:below_target, :alerted, :already_alerted].freeze
  SAFE_MARKET_ERRORS = [
    MarketDataTransportError, MarketDataTimeoutError, MarketDataHttpError,
    MarketDataInvalidResponseError, UnknownTickerError
  ].freeze
  SAFE_NOTIFICATION_ERRORS = [
    NotificationTransportError, NotificationTimeoutError, NotificationHttpError,
    NotificationRejectedError, NotificationInvalidResponseError
  ].freeze

  def initialize(check_stock_target:, on_outcome: ->(_outcome) {})
    @check_stock_target = check_stock_target
    @on_outcome = on_outcome
  end

  def call(stocks)
    outcomes = []

    stocks.each do |stock|
      outcome = check_one(stock)
      outcomes << outcome
      @on_outcome.call(outcome)
    end

    Report.new(outcomes: outcomes.freeze)
  end

  private

  def check_one(stock)
    status = @check_stock_target.call(stock)
    raise ArgumentError, "Unexpected stock check outcome: #{status.inspect}" unless SUCCESS_STATUSES.include?(status)

    Outcome.new(stock: stock, status: status).freeze
  rescue MarketDataError => error
    Outcome.new(stock: stock, status: :quote_failed,
                reason: safe_reason(error, SAFE_MARKET_ERRORS, "Market data failed")).freeze
  rescue NotificationError => error
    Outcome.new(stock: stock, status: :delivery_failed,
                reason: safe_reason(error, SAFE_NOTIFICATION_ERRORS, "Notification failed")).freeze
  end

  def safe_reason(error, known_classes, fallback)
    known_classes.include?(error.class) ? error.message : fallback
  end
end
