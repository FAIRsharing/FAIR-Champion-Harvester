# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::INCHI do
  let(:guid) { "AAAAAAAAAAAAAA-BBBBBBBBBB-C" }
  let(:url) { "https://pubchem.ncbi.nlm.nih.gov/rest/rdf/inchikey/#{guid}" }
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  before do
    allow(FAIRChampionHarvester::Core).to receive(:convertToURL).with(guid).and_return(["inchi", url])
  end

  describe ".resolve_inchi" do
    it "returns the metadata when the first fetch has no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{ content_type: "text/turtle" }, nil])

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(meta.guidtype).to eq("inchi")
      expect(meta.comments.join).to include("Found an InChI Key GUID")
    end

    it "returns the metadata when the first response type cannot be parsed" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{ content_type: "unknown" }, "first body"])
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return([nil, nil])

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(meta.full_response).to eq(["first body"])
      expect(meta.comments.join).to include("Couldn't find a parser")
    end

    it "returns the metadata when the first response is not turtle" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{ content_type: "application/json" }, "first body"])
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return(["json", "application/json"])

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(meta.comments.join).to include("expected turtle format")
    end

    it "returns the metadata when the first RDF layer lacks an attribute-of predicate" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{ content_type: "text/turtle" }, "first body"])
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return(["turtle", "text/turtle"])
      allow(FAIRChampionHarvester::Core).to receive(:parse_rdf)
      allow(SPARQL).to receive(:parse).and_return(double("query", execute: []))

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(FAIRChampionHarvester::Core).to have_received(:parse_rdf).with(meta, "first body")
      expect(meta.comments.join).to include("Could not find the sio:is_attribute_of predicate")
    end

    it "returns the metadata when the second fetch has no body" do
      cpd = double("compound URI", to_s: "https://pubchem.ncbi.nlm.nih.gov/compound/1234/")

      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return(
        [{ content_type: "text/turtle" }, "first body"],
        [{ content_type: "text/turtle" }, nil]
      )
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return(["turtle", "text/turtle"])
      allow(FAIRChampionHarvester::Core).to receive(:parse_rdf)
      allow(SPARQL).to receive(:parse).and_return(double("query", execute: [{ o: cpd }]))

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(meta.comments.join).to include("https://pubchem.ncbi.nlm.nih.gov/compound/1234")
      expect(meta.comments.join).to include("returned no message body")
    end

    it "returns the metadata when the second response is not turtle" do
      cpd = double("compound URI", to_s: "https://pubchem.ncbi.nlm.nih.gov/compound/1234/")
      harvester = double("harvester")

      stub_const("FAIRChampionHarvester::Harvester", harvester)
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return(
        [{ content_type: "text/turtle" }, "first body"],
        [{ content_type: "application/json" }, "second body"]
      )
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return(["turtle", "text/turtle"])
      allow(FAIRChampionHarvester::Core).to receive(:parse_rdf)
      allow(SPARQL).to receive(:parse).and_return(double("query", execute: [{ o: cpd }]))
      allow(harvester).to receive(:figure_out_type).and_return(["json", "application/json"])

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(meta.full_response).to eq(["first body", "second body"])
      expect(meta.comments.join).to include("Expected turtle format")
    end

    it "parses both RDF layers when PubChem resolution succeeds" do
      cpd = double("compound URI", to_s: "https://pubchem.ncbi.nlm.nih.gov/compound/1234/")
      harvester = double("harvester")

      stub_const("FAIRChampionHarvester::Harvester", harvester)
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return(
        [{ content_type: "text/turtle" }, "first body"],
        [{ content_type: "text/turtle" }, "second body"]
      )
      allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return(["turtle", "text/turtle"])
      allow(FAIRChampionHarvester::Core).to receive(:parse_rdf)
      allow(SPARQL).to receive(:parse).and_return(double("query", execute: [{ o: cpd }]))
      allow(harvester).to receive(:figure_out_type).and_return(["turtle", "text/turtle"])
      allow(harvester).to receive(:parse_rdf)

      expect(described_class.resolve_inchi(guid, meta)).to eq(meta)
      expect(FAIRChampionHarvester::Core).to have_received(:parse_rdf).with(meta, "first body")
      expect(harvester).to have_received(:parse_rdf).with(meta, "second body")
      expect(meta.full_response).to eq(["first body", "second body"])
    end
  end
end
