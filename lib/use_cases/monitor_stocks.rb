require_relative "../infrastructure/market_data/market_data_errors"
require_relative "../infrastructure/notifications/notification_errors"

class MonitorStocks
  Outcome = Struct.new(:stock, :status, :reason, keyword_init: true)
  Report = Struct.new(
    :outcomes, :checked, :alerted, :suppressed, :below_target, :failed,
    keyword_init: true
  )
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

    counts = outcomes.map(&:status).tally
    Report.new(
      outcomes: outcomes.freeze,
      checked: outcomes.length,
      alerted: counts.fetch(:alerted, 0),
      suppressed: counts.fetch(:already_alerted, 0),
      below_target: counts.fetch(:below_target, 0),
      failed: counts.fetch(:quote_failed, 0) + counts.fetch(:delivery_failed, 0)
    ).freeze
  end

  private

  def check_one(stock)
    status = @check_stock_target.call(stock)
    unless SUCCESS_STATUSES.include?(status)
      raise ArgumentError, "Unexpected stock check outcome: #{status.inspect}"
    end

    Outcome.new(stock: stock, status: status).freeze
  rescue MarketDataError => error
    failure_outcome(stock, :quote_failed, error, SAFE_MARKET_ERRORS, "Market data failed")
  rescue NotificationError => error
    failure_outcome(stock, :delivery_failed, error, SAFE_NOTIFICATION_ERRORS, "Notification failed")
  end

  def failure_outcome(stock, status, error, known_classes, fallback)
    Outcome.new(
      stock: stock,
      status: status,
      reason: safe_reason(error, known_classes, fallback)
    ).freeze
  end

  def safe_reason(error, known_classes, fallback)
    known_classes.include?(error.class) ? error.message : fallback
  end
end
