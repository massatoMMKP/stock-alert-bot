require "spec_helper"
require "tempfile"
require_relative "../../lib/domain/stock"
require_relative "../../lib/infrastructure/stock_config"

RSpec.describe StockConfig do
  subject(:stock_config) { described_class.new(path: file.path) }

  let(:file) { Tempfile.new(["stocks", ".yml"]) }

  after do
    file.close!
  end

  describe "#load" do
    def write_config(contents)
      file.rewind
      file.truncate(0)
      file.write(contents)
      file.flush
    end

    it "classifies a missing configuration file without changing the existing error contract" do
      missing = described_class.new(path: "#{file.path}.missing")
      expect { missing.load }.to raise_error(StockConfig::MissingFileError)
    end

    it "classifies invalid YAML and a configuration with no valid stocks separately" do
      write_config("stocks: [")
      expect { stock_config.load }.to raise_error(StockConfig::InvalidYamlError)

      write_config("stocks: []")
      expect { stock_config.load }.to raise_error(StockConfig::NoValidStocksError)
    end

    it "loads and normalizes percentage and absolute targets" do
      write_config(<<~YAML)
        stocks:
          - ticker: " p e t r 4 "
            purchase_price: 40.0
            target_percentage: 20.125
          - ticker: WEGE3
            target_price: 55
      YAML

      result = stock_config.load

      expect(result.errors).to be_empty
      expect(result.stocks.map(&:ticker)).to eq(["PETR4", "WEGE3"])
      expect(result.stocks).to all(be_a(Stock))
      expect(result.stocks.first.target_reached?(48.05)).to be true
      expect(result.stocks.last.target_reached?(54.99)).to be false
      expect(result.stocks.last.target_reached?(55)).to be true
    end

    it "retains valid entries around invalid entries and orders contextual errors" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            purchase_price: 40
            target_percentage: 20
          - ticker: bad
            target_price: 10
          - ticker: WEGE3
            target_price: 55
          - ticker: VALE3
            purchase_price: 60
            target_percentage: 10
            target_price: 66
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4", "WEGE3"])
      expect(result.errors.map(&:to_s)).to contain_exactly(
        "#{file.path}: item 2 (BAD), ticker: invalid format; expected four letters followed by one or two digits",
        "#{file.path}: item 4 (VALE3), target: exactly one target type must be configured"
      )
      expect(result.errors.map(&:to_s)).to eq(result.errors.map(&:to_s).sort_by do |message|
        message[/item (\d+)/, 1].to_i
      end)
    end

    it "rejects missing and non-string tickers" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 10
          - target_price: 11
          - ticker: 1234
            target_price: 12
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.map(&:to_s)).to eq([
        "#{file.path}: item 2, ticker: is required",
        "#{file.path}: item 3, ticker: must be a YAML string"
      ])
    end

    it "enforces the exact normalized ticker syntax" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 10
          - ticker: PET3
            target_price: 11
          - ticker: PETR123
            target_price: 12
          - ticker: PÉTR4
            target_price: 13
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.map(&:to_s)).to all(include("ticker: invalid format"))
      expect(result.errors.size).to eq(3)
    end

    it "rejects both, neither, incomplete, and incompatible target shapes" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 10
          - ticker: WEGE3
            purchase_price: 35
            target_percentage: 15
            target_price: 40
          - ticker: VALE3
          - ticker: ITUB4
            purchase_price: 25
          - ticker: BBAS3
            target_percentage: 10
          - ticker: BBDC4
            purchase_price: 20
            target_price: 25
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.map(&:to_s)).to eq([
        "#{file.path}: item 2 (WEGE3), target: exactly one target type must be configured",
        "#{file.path}: item 3 (VALE3), target: exactly one target type must be configured",
        "#{file.path}: item 4 (ITUB4), target: purchase_price and target_percentage must be provided together",
        "#{file.path}: item 5 (BBAS3), target: purchase_price and target_percentage must be provided together",
        "#{file.path}: item 6 (BBDC4), target: purchase_price and target_percentage must be provided together"
      ])
    end

    {
      "numeric strings" => ["target_price", '"10.5"', "must be a YAML numeric value"],
      "zero" => ["target_price", "0", "must be greater than zero"],
      "negative values" => ["target_price", "-1", "must be greater than zero"],
      "infinity" => ["target_price", ".inf", "must be finite"],
      "wrong scalar types" => ["target_price", "true", "must be a YAML numeric value"]
    }.each do |description, (field, value, reason)|
      it "rejects #{description}" do
        write_config(<<~YAML)
          stocks:
            - ticker: PETR4
              target_price: 10
            - ticker: WEGE3
              #{field}: #{value}
        YAML

        result = stock_config.load

        expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
        expect(result.errors.first.to_s).to eq(
          "#{file.path}: item 2 (WEGE3), #{field}: #{reason}"
        )
      end
    end

    it "validates every configured percentage numeric field" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 10
          - ticker: WEGE3
            purchase_price: "35"
            target_percentage: 15
          - ticker: VALE3
            purchase_price: 60
            target_percentage: 0
          - ticker: ITUB4
            purchase_price: -20
            target_percentage: 150.25
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.map(&:to_s)).to eq([
        "#{file.path}: item 2 (WEGE3), purchase_price: must be a YAML numeric value",
        "#{file.path}: item 3 (VALE3), target_percentage: must be greater than zero",
        "#{file.path}: item 4 (ITUB4), purchase_price: must be greater than zero"
      ])
    end

    it "accepts positive integer, float, fractional, and above-100 values" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            purchase_price: 10
            target_percentage: 150.25
          - ticker: WEGE3
            target_price: 55.5
      YAML

      result = stock_config.load

      expect(result.errors).to be_empty
      expect(result.stocks.first.target_reached?(25.03)).to be true
      expect(result.stocks.last.target_reached?(55.5)).to be true
    end

    it "lets the first fully valid normalized duplicate win" do
      write_config(<<~YAML)
        stocks:
          - ticker: " petr4 "
            target_price: 10
          - ticker: P E T R 4
            target_price: 11
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.first.to_s).to eq(
        "#{file.path}: item 2 (PETR4), ticker: target already defined by item 1"
      )
    end

    it "does not let an invalid entry reserve a normalized ticker" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 0
          - ticker: " petr4 "
            target_price: 10
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.map(&:to_s)).to eq([
        "#{file.path}: item 1 (PETR4), target_price: must be greater than zero"
      ])
    end

    it "rejects non-hash entries without losing valid entries" do
      write_config(<<~YAML)
        stocks:
          - ticker: PETR4
            target_price: 10
          - not-a-stock
      YAML

      result = stock_config.load

      expect(result.stocks.map(&:ticker)).to eq(["PETR4"])
      expect(result.errors.first.to_s).to eq(
        "#{file.path}: item 2, item: must be a mapping"
      )
    end

    it "raises a clean fatal error for malformed YAML" do
      write_config("stocks:\n  - ticker: [\n")

      expect { stock_config.load }
        .to raise_error(StockConfig::ConfigurationError, /#{Regexp.escape(file.path)}: invalid YAML/)
    end

    {
      "a non-mapping root" => "- PETR4\n",
      "a missing stocks collection" => "settings: {}\n",
      "a non-array stocks collection" => "stocks: {}\n"
    }.each do |description, yaml|
      it "raises a fatal error for #{description}" do
        write_config(yaml)

        expect { stock_config.load }
          .to raise_error(StockConfig::ConfigurationError, /#{Regexp.escape(file.path)}/)
      end
    end

    it "raises a fatal error when no valid stocks remain" do
      write_config(<<~YAML)
        stocks:
          - ticker: bad
            target_price: 10
      YAML

      expect { stock_config.load }
        .to raise_error(StockConfig::ConfigurationError, /no valid stocks/)
    end

    it "keeps YAML aliases disabled" do
      write_config(<<~YAML)
        defaults: &defaults
          target_price: 10
        stocks:
          - <<: *defaults
            ticker: PETR4
      YAML

      expect { stock_config.load }
        .to raise_error(StockConfig::ConfigurationError, /aliases are not allowed/)
    end

    it "keeps custom YAML objects disabled" do
      write_config("--- !ruby/object:Object {}\n")

      expect { stock_config.load }
        .to raise_error(StockConfig::ConfigurationError, /custom objects are not allowed/)
    end

    it "raises the expected fatal error for an unreadable path" do
      missing_config = described_class.new(path: "#{file.path}.missing")

      expect { missing_config.load }
        .to raise_error(StockConfig::ConfigurationError, /unable to read configuration/)
    end
  end
end
