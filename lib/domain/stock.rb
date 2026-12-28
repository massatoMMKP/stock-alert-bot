require "bigdecimal"

class Stock
  attr_reader :ticker

  def initialize(ticker:, purchase_price: nil, target_percentage: nil, target_price: nil)
    validate_target_shape(purchase_price, target_percentage, target_price)

    @ticker = ticker
    @target_price = normalized_target_price(
      purchase_price,
      target_percentage,
      target_price
    )
  end

  def target_reached?(current_price)
    normalize(decimal_value(current_price, "current_price")) >= @target_price
  end

  private

  def validate_target_shape(purchase_price, target_percentage, target_price)
    purchase_price_present = !purchase_price.nil?
    target_percentage_present = !target_percentage.nil?

    if purchase_price_present != target_percentage_present
      raise ArgumentError,
            "purchase_price and target_percentage must be provided together"
    end

    percentage_target = purchase_price_present && target_percentage_present
    absolute_target = !target_price.nil?

    return if percentage_target != absolute_target

    raise ArgumentError, "exactly one target must be provided"
  end

  def normalized_target_price(purchase_price, target_percentage, target_price)
    threshold = if target_price
                  decimal_value(target_price, "target_price")
                else
                  purchase = decimal_value(purchase_price, "purchase_price")
                  percentage = decimal_value(
                    target_percentage,
                    "target_percentage"
                  )
                  purchase * (BigDecimal("1") + percentage / 100)
                end

    normalize(threshold)
  end

  def decimal_value(value, field)
    unless value.is_a?(Numeric) && value.respond_to?(:finite?) && value.finite?
      raise ArgumentError, "#{field} must be a finite numeric value"
    end

    BigDecimal(value.to_s)
  rescue ArgumentError
    raise ArgumentError, "#{field} must be a finite numeric value"
  end

  def normalize(value)
    value.round(2, BigDecimal::ROUND_HALF_UP)
  end
end
