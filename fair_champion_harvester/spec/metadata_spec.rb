# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::MetadataObject do
  describe ".clear_comments" do
    it "resets class-level comments" do
      described_class.instance_variable_set(:@comments, ["old comment"])

      described_class.clear_comments

      expect(described_class.comments).to eq([])
    end
  end

  describe "#merge_hash" do
    it "merges incoming values into the metadata hash" do
      meta = described_class.new
      meta.hash = { "name" => "old" }

      meta.merge_hash("name" => "new", "identifier" => "id")

      expect(meta.hash).to eq("name" => "new", "identifier" => "id")
    end
  end

  describe "#rdf" do
    it "returns the RDF graph" do
      meta = described_class.new

      expect(meta.rdf).to equal(meta.graph)
    end
  end
end
