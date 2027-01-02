require "bigdecimal"
require "yaml"
require_relative "../domain/stock"

class StockConfig
  class ConfigurationError < StandardError; end
  class MissingFileError < ConfigurationError; end
  class InvalidYamlError < ConfigurationError; end
  class NoValidStocksError < ConfigurationError; end

  Result = Struct.new(:stocks, :errors, keyword_init: true)
  EntryError = Struct.new(:path, :item, :ticker, :field, :reason, keyword_init: true) do
    def to_s
      ticker_context = ticker ? " (#{ticker})" : ""
      "#{path}: item #{item}#{ticker_context}, #{field}: #{reason}"
    end
  end

  def initialize(path:)
    @path = path
  end

  def load
    entries = stock_entries(load_document)
    stocks = []
    errors = []
    claimed_tickers = {}

    entries.each_with_index do |attributes, offset|
      stock, error = build_entry(attributes, offset + 1, claimed_tickers)
      stocks << stock if stock
      errors << error if error
    end

    if stocks.empty?
      raise NoValidStocksError, "#{@path}: no valid stocks configured"
    end

    Result.new(stocks: stocks.freeze, errors: errors.freeze).freeze
  end

  private

  def load_document
    YAML.safe_load_file(@path, aliases: false)
  rescue Psych::AliasesNotEnabled, Psych::BadAlias
    raise ConfigurationError, "#{@path}: YAML aliases are not allowed"
  rescue Psych::DisallowedClass
    raise ConfigurationError, "#{@path}: custom objects are not allowed"
  rescue Psych::SyntaxError
    raise InvalidYamlError, "#{@path}: invalid YAML"
  rescue Errno::ENOENT
    raise MissingFileError, "#{@path}: unable to read configuration"
  rescue SystemCallError
    raise ConfigurationError, "#{@path}: unable to read configuration"
  end

  def stock_entries(config)
    unless config.is_a?(Hash)
      raise ConfigurationError, "#{@path}: root must be a mapping"
    end

    unless config.key?("stocks")
      raise ConfigurationError, "#{@path}: stocks collection is required"
    end

    unless config["stocks"].is_a?(Array)
      raise ConfigurationError, "#{@path}: stocks must be an array"
    end

    config["stocks"]
  end

  def build_entry(attributes, item, claimed_tickers)
    unless attributes.is_a?(Hash)
      return [nil, entry_error(item, nil, "item", "must be a mapping")]
    end

    ticker, ticker_error = validated_ticker(attributes, item)
    return [nil, ticker_error] if ticker_error

    target_values, target_error = validated_target(attributes, item, ticker)
    return [nil, target_error] if target_error

    if claimed_tickers.key?(ticker)
      reason = "target already defined by item #{claimed_tickers.fetch(ticker)}"
      return [nil, entry_error(item, ticker, "ticker", reason)]
    end

    stock = Stock.new(ticker: ticker, **target_values)
    claimed_tickers[ticker] = item

    [stock, nil]
  end

  def validated_ticker(attributes, item)
    unless attributes.key?("ticker")
      return [nil, entry_error(item, nil, "ticker", "is required")]
    end

    raw_ticker = attributes["ticker"]
    unless raw_ticker.is_a?(String)
      return [nil, entry_error(item, nil, "ticker", "must be a YAML string")]
    end

    ticker = raw_ticker.gsub(/[[:space:]]+/, "").upcase
    unless ticker.match?(/\A[A-Z]{4}\d{1,2}\z/)
      reason = "invalid format; expected four letters followed by one or two digits"
      return [nil, entry_error(item, ticker, "ticker", reason)]
    end

    [ticker, nil]
  end

  def validated_target(attributes, item, ticker)
    purchase_present = attributes.key?("purchase_price")
    percentage_present = attributes.key?("target_percentage")
    absolute_present = attributes.key?("target_price")

    if purchase_present != percentage_present
      reason = "purchase_price and target_percentage must be provided together"
      return [nil, entry_error(item, ticker, "target", reason)]
    end

    percentage_target = purchase_present && percentage_present
    if percentage_target == absolute_present
      reason = "exactly one target type must be configured"
      return [nil, entry_error(item, ticker, "target", reason)]
    end

    fields = percentage_target ? %w[purchase_price target_percentage] : %w[target_price]
    values = {}

    fields.each do |field|
      value, error = validated_decimal(attributes[field], item, ticker, field)
      return [nil, error] if error

      values[field.to_sym] = value
    end

    [values, nil]
  end

  def validated_decimal(value, item, ticker, field)
    unless value.is_a?(Integer) || value.is_a?(Float)
      reason = "must be a YAML numeric value"
      return [nil, entry_error(item, ticker, field, reason)]
    end

    if value.is_a?(Float) && !value.finite?
      return [nil, entry_error(item, ticker, field, "must be finite")]
    end

    unless value.positive?
      return [nil, entry_error(item, ticker, field, "must be greater than zero")]
    end

    [BigDecimal(value.to_s), nil]
  end

  def entry_error(item, ticker, field, reason)
    EntryError.new(
      path: @path,
      item: item,
      ticker: ticker,
      field: field,
      reason: reason
    )
  end
end
