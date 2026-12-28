class CheckStockTarget
  def initialize(market_data:, notifier:, alert_suppression: ->(_stock) { false })
    @market_data = market_data
    @notifier = notifier
    @alert_suppression = alert_suppression
  end

  def call(stock)
    current_price = @market_data.price_for(stock.ticker)

    return :below_target unless stock.target_reached?(current_price)
    return :already_alerted if @alert_suppression.call(stock)

    @notifier.notify(stock, current_price)
    :alerted
  end
end
