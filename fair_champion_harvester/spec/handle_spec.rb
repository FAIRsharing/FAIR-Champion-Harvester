# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Handle do
  describe ".resolve_handle" do
    it "converts the handle to a URL and resolves it as a URI" do
      meta = FAIRChampionHarvester::MetadataObject.new

      allow(FAIRChampionHarvester::Core).to receive(:convertToURL).with("12345/example").and_return(
        ["handle", "http://hdl.handle.net/12345/example"]
      )
      allow(FAIRChampionHarvester::Uri).to receive(:resolve_uri)

      expect(described_class.resolve_handle("12345/example", meta)).to eq(meta)
      expect(meta.guidtype).to eq("handle")
      expect(meta.comments.join).to include("Found a non-DOI Handle")
      expect(FAIRChampionHarvester::Uri).to have_received(:resolve_uri).with(
        "http://hdl.handle.net/12345/example",
        meta
      )
    end
  end
end
