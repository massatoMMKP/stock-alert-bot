require "bigdecimal"
require "spec_helper"
require_relative "../../lib/domain/stock"

RSpec.describe Stock do
  describe "#target_reached?" do
    context "with a percentage target" do
      subject(:stock) do
        described_class.new(
          ticker: "WEGE3",
          purchase_price: BigDecimal("40.00"),
          target_percentage: BigDecimal("20")
        )
      end

      it "is reached at the normalized target price" do
        expect(stock.target_reached?(BigDecimal("48.00"))).to be true
      end

      it "is reached above the normalized target price" do
        expect(stock.target_reached?(BigDecimal("48.01"))).to be true
      end

      it "is not reached one cent below the normalized target price" do
        expect(stock.target_reached?(BigDecimal("47.99"))).to be false
      end
    end

    context "with an absolute target" do
      subject(:stock) do
        described_class.new(
          ticker: "WEGE3",
          target_price: BigDecimal("55.00")
        )
      end

      it "is reached at the normalized target price" do
        expect(stock.target_reached?(BigDecimal("55.00"))).to be true
      end

      it "is reached above the normalized target price" do
        expect(stock.target_reached?(BigDecimal("55.01"))).to be true
      end

      it "is not reached one cent below the normalized target price" do
        expect(stock.target_reached?(BigDecimal("54.99"))).to be false
      end
    end

    it "rounds an absolute target half up to two decimal places" do
      stock = described_class.new(
        ticker: "WEGE3",
        target_price: BigDecimal("10.525")
      )

      expect(stock.target_reached?(BigDecimal("10.52"))).to be false
      expect(stock.target_reached?(BigDecimal("10.53"))).to be true
    end

    it "rounds an observed price half up to two decimal places" do
      stock = described_class.new(
        ticker: "WEGE3",
        target_price: BigDecimal("10.53")
      )

      expect(stock.target_reached?(BigDecimal("10.524"))).to be false
      expect(stock.target_reached?(BigDecimal("10.525"))).to be true
    end

    it "preserves fractional percentage precision until the monetary threshold is rounded" do
      stock = described_class.new(
        ticker: "WEGE3",
        purchase_price: BigDecimal("100"),
        target_percentage: BigDecimal("0.125")
      )

      expect(stock.target_reached?(BigDecimal("100.12"))).to be false
      expect(stock.target_reached?(BigDecimal("100.13"))).to be true
    end

    it "accepts ordinary finite numeric observations through decimal conversion" do
      stock = described_class.new(
        ticker: "WEGE3",
        target_price: BigDecimal("10.53")
      )

      expect(stock.target_reached?(10.525)).to be true
    end

    it "rejects nonfinite and unsupported observations" do
      stock = described_class.new(
        ticker: "WEGE3",
        target_price: BigDecimal("10.53")
      )

      expect { stock.target_reached?(Float::INFINITY) }
        .to raise_error(ArgumentError, /current_price.*finite numeric value/)
      expect { stock.target_reached?("10.53") }
        .to raise_error(ArgumentError, /current_price.*finite numeric value/)
    end
  end

  describe "target shape validation" do
    it "rejects percentage and absolute targets together" do
      expect do
        described_class.new(
          ticker: "WEGE3",
          purchase_price: BigDecimal("40.00"),
          target_percentage: BigDecimal("20"),
          target_price: BigDecimal("55.00")
        )
      end.to raise_error(ArgumentError, /exactly one target/)
    end

    it "rejects a stock without a target" do
      expect do
        described_class.new(ticker: "WEGE3")
      end.to raise_error(ArgumentError, /exactly one target/)
    end

    it "rejects incomplete percentage fields" do
      expect do
        described_class.new(
          ticker: "WEGE3",
          purchase_price: BigDecimal("40.00")
        )
      end.to raise_error(ArgumentError, /purchase_price.*target_percentage/)

      expect do
        described_class.new(
          ticker: "WEGE3",
          target_percentage: BigDecimal("20")
        )
      end.to raise_error(ArgumentError, /purchase_price.*target_percentage/)
    end
  end
end
