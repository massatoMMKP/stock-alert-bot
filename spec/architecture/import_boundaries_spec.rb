require "spec_helper"
require_relative "../support/import_boundaries"

RSpec.describe ImportBoundaries do
  describe ".violations" do
    it "allows the domain to load its numeric dependency" do
      expect(described_class.violations('require "bigdecimal"', layer: :domain)).to be_empty
    end

    it "rejects domain imports of external technologies and infrastructure" do
      ['require "json"', 'require("net/http")', 'Kernel.require "yaml"', 'require_relative "../infrastructure/stock_config"'].each do |source|
        expect(described_class.violations(source, layer: :domain)).not_to be_empty
      end
    end

    it "rejects concrete providers in use cases while allowing application dependencies" do
      expect(described_class.violations('require_relative "../application/operational_errors"', layer: :use_cases)).to be_empty
      expect(described_class.violations('require_relative "../infrastructure/market_data/brapi_provider"', layer: :use_cases)).not_to be_empty
    end

    it "fails closed for dynamic imports and ignores comments and strings" do
      expect(described_class.violations('require name', layer: :domain)).not_to be_empty
      expect(described_class.violations('require "#{name}"', layer: :domain)).not_to be_empty
      expect(described_class.violations('# require "json"', layer: :domain)).to be_empty
      expect(described_class.violations('message = "require json"', layer: :domain)).to be_empty
    end
  end

  it "keeps domain and use case imports within their boundaries" do
    root = File.expand_path("../..", __dir__)
    { domain: "lib/domain/**/*.rb", use_cases: "lib/use_cases/**/*.rb" }.each do |layer, pattern|
      Dir.glob(File.join(root, pattern)).each do |path|
        expect(described_class.violations(File.read(path), layer: layer)).to be_empty, "Forbidden import in #{path}"
      end
    end
  end
end
