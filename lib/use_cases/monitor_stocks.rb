require_relative "../application/operational_errors"

class MonitorStocks
  Outcome = Struct.new(:stock, :status, :reason, :code, keyword_init: true)
  Report = Struct.new(
    :outcomes, :checked, :alerted, :suppressed, :below_target, :failed,
    keyword_init: true
  )
  SUCCESS_STATUSES = [:below_target, :alerted, :already_alerted].freeze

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

    build_report(outcomes)
  end

  private

  def build_report(outcomes)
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

  def check_one(stock)
    status = @check_stock_target.call(stock)
    unless SUCCESS_STATUSES.include?(status)
      raise ArgumentError, "Unexpected stock check outcome: #{status.inspect}"
    end

    Outcome.new(stock: stock, status: status).freeze
  rescue MarketDataError => error
    failure_outcome(stock, :quote_failed, error)
  rescue NotificationError => error
    failure_outcome(stock, :delivery_failed, error)
  end

  def failure_outcome(stock, status, error)
    Outcome.new(
      stock: stock,
      status: status,
      reason: OperationalErrorReason.for(error),
      code: OperationalErrorReason.code_for(error)
    ).freeze
  end
end
