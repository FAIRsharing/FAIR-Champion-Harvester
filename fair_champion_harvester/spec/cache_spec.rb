# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Cache do
  describe ".writeRDFCache" do
    it "writes the RDF graph and source body cache files" do
      body = "cache spec rdf body #{object_id}"
      filename = Digest::MD5.hexdigest(body)
      graph_file = "/tmp/#{filename}_graph"
      body_file = "/tmp/#{filename}_graphbody"
      statement = RDF::Statement(
        RDF::URI("https://example.org/subject"),
        RDF::URI("https://example.org/predicate"),
        RDF::Literal("object")
      )
      reader = double("reader")

      allow(reader).to receive(:each_statement).and_yield(statement)

      described_class.writeRDFCache(reader, body)

      expect(File.binread(body_file)).to eq(body)
      graph = Marshal.load(File.binread(graph_file))
      expect(graph.statements.to_a).to include(statement)
    ensure
      File.delete(graph_file) if graph_file && File.exist?(graph_file)
      File.delete(body_file) if body_file && File.exist?(body_file)
    end
  end

  describe ".writeToCache" do
    it "writes response headers, body, and final URI cache files" do
      uri = "https://example.org/cache-spec/#{object_id}"
      headers = { "Accept" => "application/json" }
      filename = Digest::MD5.hexdigest(uri + headers.to_s)
      head_file = "/tmp/#{filename}_head"
      body_file = "/tmp/#{filename}_body"
      uri_file = "/tmp/#{filename}_uri"
      head = { content_type: "application/json" }
      body = '{"name":"dataset"}'
      final_uri = "https://example.org/final"

      described_class.writeToCache(uri, headers, head, body, final_uri)

      expect(Marshal.load(File.binread(head_file))).to eq(head)
      expect(Marshal.load(File.binread(body_file))).to eq(body)
      expect(Marshal.load(File.binread(uri_file))).to eq(final_uri)
    ensure
      File.delete(head_file) if head_file && File.exist?(head_file)
      File.delete(body_file) if body_file && File.exist?(body_file)
      File.delete(uri_file) if uri_file && File.exist?(uri_file)
    end
  end
end
