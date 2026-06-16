# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::CommonQueries do
  ValueNode = Struct.new(:value)

  let(:graph) { RDF::Graph.new }
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  def parsed_queries_return(*results)
    queries = results.map do |result|
      double("query", execute: result)
    end

    allow(SPARQL).to receive(:parse).and_return(*queries)
  end

  describe ".GetSelfIdentifier" do
    it "finds schema.org PropertyValue identifiers" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["http://schema.org/identifier"])
      parsed_queries_return([{ identifier: ValueNode.new("schema-property-id") }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq(["schema-property-id"])
      expect(meta.comments.join).to include("PropertyValue")
    end

    it "skips malformed schema.org PropertyValue identifiers" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["http://schema.org/identifier"])
      parsed_queries_return([{ identifier: Object.new }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq([])
      expect(meta.comments.join).to include("PropertyValue did not have the expected structure")
    end

    it "finds simple schema.org identifier values when PropertyValue identifiers are absent" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["https://schema.org/identifier"])
      parsed_queries_return([], [{ identifier: ValueNode.new("schema-simple-id") }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq(["schema-simple-id"])
      expect(meta.comments.join).to include("string or URI value")
    end

    it "skips malformed simple schema.org identifier values" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["https://schema.org/identifier"])
      parsed_queries_return([], [{ identifier: Object.new }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq([])
      expect(meta.comments.join).to include("simple value did not have the expected structure")
    end

    it "finds non-schema identifier predicate values" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["http://purl.org/dc/terms/identifier"])
      parsed_queries_return([{ identifier: ValueNode.new("dc-id") }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq(["dc-id"])
      expect(meta.comments.join).to include("as a string or URI")
    end

    it "skips malformed non-schema identifier predicate values" do
      stub_const("FAIRChampionHarvester::Utils::SELF_IDENTIFIER_PREDICATES", ["http://purl.org/dc/terms/identifier"])
      parsed_queries_return([{ identifier: Object.new }])

      expect(described_class.GetSelfIdentifier(graph, meta)).to eq([])
      expect(meta.comments.join).to include("simple identifier predicate did not have the expected structure")
    end
  end

  describe ".GetDataIdentifier" do
    it "finds schema.org distribution identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/distribution"])
      parsed_queries_return([{ o: ValueNode.new("distribution-id") }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to eq("distribution-id")
      expect(meta.comments.join).to include("Schema.org distribution property")
    end

    it "skips malformed schema.org distribution identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/distribution"])
      parsed_queries_return([{ o: Object.new }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to be_nil
      expect(meta.comments.join).to include("data identifier did not have the expected structure")
    end

    it "finds DCAT identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://www.w3.org/ns/dcat#dataset"])
      parsed_queries_return([{ o: ValueNode.new("dcat-object"), b: ValueNode.new("dcat-id") }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to eq("dcat-id")
      expect(meta.comments.join).to include("using DCAT")
    end

    it "skips malformed DCAT identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://www.w3.org/ns/dcat#dataset"])
      parsed_queries_return([{ o: Object.new, b: ValueNode.new("dcat-id") }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to be_nil
      expect(meta.comments.join).to include("data identifier did not have the expected structure")
    end

    it "finds schema.org mainEntity identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/mainEntity"])
      parsed_queries_return([{ o: ValueNode.new("main-entity-id") }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to eq("main-entity-id")
      expect(meta.comments.join).to include("schema:mainEntity")
    end

    it "skips malformed schema.org mainEntity identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/mainEntity"])
      parsed_queries_return([{ o: Object.new }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to be_nil
      expect(meta.comments.join).to include("data identifier did not have the expected structure")
    end

    it "finds generic data predicate identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/contentUrl"])
      parsed_queries_return([{ o: ValueNode.new("content-url-id") }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to eq("content-url-id")
      expect(meta.comments.join).to include("using http://schema.org/contentUrl")
    end

    it "skips malformed generic data predicate identifiers" do
      stub_const("FAIRChampionHarvester::Utils::DATA_PREDICATES", ["http://schema.org/contentUrl"])
      parsed_queries_return([{ o: Object.new }])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to be_nil
      expect(meta.comments.join).to include("data identifier did not have the expected structure")
    end

    it "returns nil when no data identifier predicate matches" do
      stub_const(
        "FAIRChampionHarvester::Utils::DATA_PREDICATES",
        [
          "http://schema.org/distribution",
          "http://www.w3.org/ns/dcat#dataset",
          "http://schema.org/mainEntity",
          "http://schema.org/contentUrl"
        ]
      )
      parsed_queries_return([], [], [], [])

      expect(described_class.GetDataIdentifier(graph: graph, meta: meta)).to be_nil
      expect(meta.comments.join).to include("No data identifier found")
    end
  end
end
