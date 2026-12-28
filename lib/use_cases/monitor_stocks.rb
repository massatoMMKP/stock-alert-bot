class MonitorStocks
  Outcome = Struct.new(:stock, :status, :reason, keyword_init: true)
  Report = Struct.new(:outcomes, keyword_init: true)

  def initialize(check_stock_target:, on_outcome: ->(_outcome) {})
    @check_stock_target = check_stock_target
    @on_outcome = on_outcome
  end

  def call(stocks)
    outcomes = []

    stocks.each do |stock|
      outcome = Outcome.new(stock: stock, status: @check_stock_target.call(stock))
      outcomes << outcome
      @on_outcome.call(outcome)
    end

    Report.new(outcomes: outcomes.freeze)
  end
end
