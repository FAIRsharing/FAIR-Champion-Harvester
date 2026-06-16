# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Core do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  def http_chain(response_or_error)
    request = double("http request")
    follower = double("http follower")

    allow(HTTP).to receive(:headers).and_return(request)
    allow(request).to receive(:follow).and_return(follower)

    if response_or_error.is_a?(Exception)
      allow(follower).to receive(:get).and_raise(response_or_error)
    else
      allow(follower).to receive(:get).and_return(response_or_error)
    end
  end

  def http_response(success:, status: "200 OK", uri: "https://example.org/final", body: "body", headers: {})
    double(
      "http response",
      status: double("status", success?: success, to_s: status),
      uri: URI(uri),
      body: double("body", to_s: body),
      headers: headers
    )
  end

  describe ".parse_link_http_headers" do
    def hdr(link_value)
      { link: link_value }
    end

    it "returns [] when link header is absent" do
      expect(described_class.parse_link_http_headers({})).to eq([])
    end

    it "returns [] when link header is nil" do
      expect(described_class.parse_link_http_headers(hdr(nil))).to eq([])
    end

    context "with a single String (traditional comma-separated header)" do
      it "extracts an 'alternate' URL" do
        result = described_class.parse_link_http_headers(hdr('<https://example.org/meta>; rel="alternate"'))
        expect(result).to eq(["https://example.org/meta"])
      end

      it "extracts a 'describedby' URL" do
        result = described_class.parse_link_http_headers(hdr('<https://example.org/desc>; rel="describedby"'))
        expect(result).to eq(["https://example.org/desc"])
      end

      it "extracts a 'meta' URL" do
        result = described_class.parse_link_http_headers(hdr('<https://example.org/meta>; rel="meta"'))
        expect(result).to eq(["https://example.org/meta"])
      end

      it "ignores unrecognised rel types (e.g. 'cite-as')" do
        result = described_class.parse_link_http_headers(hdr('<https://example.org/cite>; rel="cite-as"'))
        expect(result).to be_empty
      end

      it "handles multiple comma-separated entries in one string" do
        result = described_class.parse_link_http_headers(
          hdr('<https://example.org/a>; rel="alternate", <https://example.org/b>; rel="describedby"')
        )
        expect(result).to contain_exactly("https://example.org/a", "https://example.org/b")
      end

      it "correctly parses hyphenated rel types (regex fix: \\w+ -> [\\w-]+)" do
        result = described_class.parse_link_http_headers(
          hdr('<https://example.org/cite>; rel="cite-as", <https://example.org/desc>; rel="describedby"')
        )
        expect(result).to eq(["https://example.org/desc"])
      end

      it "skips entries with no angle-bracket URL" do
        result = described_class.parse_link_http_headers(hdr('no-url-here; rel="alternate"'))
        expect(result).to be_empty
      end
    end

    context "with an Array (one element per Link: header line)" do
      it "extracts URLs from all headers" do
        result = described_class.parse_link_http_headers(hdr([
          '<https://example.org/a>; rel="alternate"',
          '<https://example.org/b>; rel="describedby"'
        ]))
        expect(result).to contain_exactly("https://example.org/a", "https://example.org/b")
      end

      it "handles comma-separated entries within individual array elements" do
        result = described_class.parse_link_http_headers(hdr([
          '<https://example.org/a>; rel="alternate", <https://example.org/b>; rel="meta"',
          '<https://example.org/c>; rel="describedby"'
        ]))
        expect(result).to contain_exactly(
          "https://example.org/a",
          "https://example.org/b",
          "https://example.org/c"
        )
      end
    end

    context "with FairSharing-style multi-header response" do
      let(:fairsharing_headers) do
        hdr([
          '<https://fairsharing.org/1547>; rel="cite-as"',
          '<https://fairsharing.org/1547>; rel="describedby"; type="application/ld+json"',
          '<https://fairsharing.org/1547>; rel="describedby"; type="application/json"',
          '<https://api.fairsharing.org/oai?verb=GetRecord&metadataPrefix=oai_dc&identifier=oai:fairsharing_record:FAIRsharing.1547>; rel="describedby"; type="text/xml"'
        ])
      end

      it "returns describedby URLs and ignores cite-as" do
        result = described_class.parse_link_http_headers(fairsharing_headers)
        expect(result).to include("https://fairsharing.org/1547")
        expect(result).to include(
          "https://api.fairsharing.org/oai?verb=GetRecord&metadataPrefix=oai_dc&identifier=oai:fairsharing_record:FAIRsharing.1547"
        )
      end

      it "does not include the cite-as URL as a separate entry" do
        result = described_class.parse_link_http_headers(fairsharing_headers)
        expect(result.count("https://fairsharing.org/1547")).to eq(2)
      end
    end
  end

  describe ".resolveit" do
    it "routes InChI, handle, URI, and DOI GUIDs to their resolvers" do
      allow(FAIRChampionHarvester::INCHI).to receive(:resolve_inchi) { |_guid, incoming| incoming.comments << "inchi" }
      allow(FAIRChampionHarvester::Handle).to receive(:resolve_handle) { |_guid, incoming| incoming.comments << "handle" }
      allow(FAIRChampionHarvester::Uri).to receive(:resolve_uri) { |_guid, incoming| incoming.comments << "uri" }
      allow(FAIRChampionHarvester::DOI).to receive(:resolve_doi) { |_guid, incoming| incoming.comments << "doi" }

      described_class.resolveit("AAAAAAAAAAAAAA-BBBBBBBBBB-C")
      described_class.resolveit("12345/example")
      described_class.resolveit("https://example.org/data")
      described_class.resolveit("10.1234/example")

      expect(FAIRChampionHarvester::INCHI).to have_received(:resolve_inchi)
      expect(FAIRChampionHarvester::Handle).to have_received(:resolve_handle).at_least(:once)
      expect(FAIRChampionHarvester::Uri).to have_received(:resolve_uri)
      expect(FAIRChampionHarvester::DOI).to have_received(:resolve_doi)
    end

    it "marks unknown GUIDs" do
      result = described_class.resolveit("not a guid")

      expect(result.guidtype).to eq("unknown")
      expect(result.comments.join).to include("did not correspond to any known GUID format")
    end
  end

  describe ".convertToURL" do
    it "converts each supported GUID type to a resolver URL" do
      expect(described_class.convertToURL("AAAAAAAAAAAAAA-BBBBBBBBBB-C")).to eq(
        ["inchi", "https://pubchem.ncbi.nlm.nih.gov/rest/rdf/inchikey/AAAAAAAAAAAAAA-BBBBBBBBBB-C"]
      )
      expect(described_class.convertToURL("abc/def")).to eq(["handle", "http://hdl.handle.net/abc/def"])
      expect(described_class.convertToURL("12345/ABC")).to eq(["handle", "http://hdl.handle.net/12345/ABC"])
      expect(described_class.convertToURL("10.1234/example")).to eq(["doi", "https://doi.org/10.1234/example"])
      expect(described_class.convertToURL("https://n2t.net/ark:/12345/example")).to eq(
        ["uri", "https://n2t.net/ark:/12345/example"]
      )
      expect(described_class.convertToURL("ark:/12345/example")).to eq(["uri", "ark:/12345/example"])
      expect(described_class.convertToURL("not a guid")).to eq([nil, nil])
    end

    it "converts handle2 and ARK values when their specific rules are reached" do
      stub_const(
        "FAIRChampionHarvester::Utils::GUID_TYPES",
        {
          "handle2" => %r{^\d{4,5}/[-._;()/:A-Z0-9]+$}i,
          "ark_url" => %r{https?://[^\s/]+?/ark:(?:/)?[0-9]+/[a-z0-9~=+*@_$.\-/]+}i,
          "ark" => %r{\bark:(?:/)?[0-9]+/[a-z0-9~=+*@_$.\-/]+}i
        }
      )

      expect(described_class.convertToURL("12345/ABC")).to eq(["handle", "http://hdl.handle.net/12345/ABC"])
      expect(described_class.convertToURL("https://n2t.net/ark:/12345/example")).to eq(
        ["ark_url", "https://n2t.net/ark:/12345/example"]
      )
      expect(described_class.convertToURL("ark:/12345/example")).to eq(["ark", "https://n2t.net/ark:/12345/example"])
    end
  end

  describe ".typeit" do
    it "returns the detected type or false" do
      expect(described_class.typeit("10.1234/example")).to eq("doi")
      expect(described_class.typeit("not a guid")).to be(false)
    end
  end

  describe ".parse_text" do
    it "delegates plain text bodies to Tika" do
      expect(FAIRChampionHarvester::Tika).to receive(:do_tika).with(meta, "plain text")

      described_class.parse_text(meta, "plain text")

      expect(meta.comments.join).to include("Plain Text cannot be mapped")
    end
  end

  describe ".parse_json" do
    it "merges JSON into the metadata hash" do
      expect(described_class.parse_json(meta, '{"name":"dataset"}')).to eq("name" => "dataset")
    end
  end

  describe ".parse_rdf" do
    before do
      allow(FAIRChampionHarvester::Cache).to receive(:checkRDFCache).and_return(double("empty graph", size: 0))
    end

    it "returns early for nil and blank bodies" do
      expect(described_class.parse_rdf(meta, nil)).to eq(meta)
      expect(described_class.parse_rdf(meta, "   ")).to eq(meta)
      expect(meta.comments.join).to include("appears to have no content")
    end

    it "merges cached RDF graphs" do
      graph = double("cached graph", size: 1, to_a: ["cached triple"])
      allow(FAIRChampionHarvester::Cache).to receive(:checkRDFCache).and_return(graph)
      expect(meta).to receive(:merge_rdf).with(["cached triple"])

      expect(described_class.parse_rdf(meta, String.new("@prefix ex: <https://example.org/> ."))).to eq(meta)
    end

    it "reports when no RDF format can be detected" do
      allow(RDF::Format).to receive(:for).and_return(nil)

      expect(described_class.parse_rdf(meta, String.new("not rdf"))).to eq(meta)
      expect(meta.comments.join).to include("Unable to find an RDF reader type")
    end

    it "reports when the RDF reader cannot be created" do
      reader_class = double("reader class")
      format = double("format", reader: reader_class)
      allow(RDF::Format).to receive(:for).with(content_type: "application/ld+json").and_return(format)
      allow(reader_class).to receive(:new).and_raise(StandardError)

      expect(described_class.parse_rdf(meta, String.new('{ "@context": {} }'), "application/ld+json")).to eq(meta)
      expect(meta.comments.join).to include("failed to parse")
    end

    it "reports when the reader has no statements" do
      reader = double("reader", size: 0)
      reader_class = double("reader class", new: reader)
      format = double("format", reader: reader_class)
      allow(RDF::Format).to receive(:for).with(content_type: "application/ld+json").and_return(format)

      expect(described_class.parse_rdf(meta, String.new('{ "@context": {} }'), "application/ld+json")).to eq(meta)
      expect(meta.comments.join).to include("failed to parse")
    end

    it "writes parsed RDF to cache and merges the parsed triples" do
      first_reader = double("first reader", size: 1)
      cache_reader = double("cache reader")
      merge_reader = double("merge reader", to_a: ["parsed triple"])
      reader_class = double("reader class")
      format = double("format", reader: reader_class)

      allow(RDF::Format).to receive(:for).with(content_type: "application/ld+json").and_return(format)
      allow(reader_class).to receive(:new).and_return(first_reader, cache_reader, merge_reader)
      expect(FAIRChampionHarvester::Cache).to receive(:writeRDFCache).with(cache_reader, '{ "@context": {} }')
      expect(meta).to receive(:merge_rdf).with(["parsed triple"])

      described_class.parse_rdf(meta, String.new('{ "@context": {} }'), "application/ld+json")
    end

    it "records RDF::ReaderError failures" do
      first_reader = double("first reader", size: 1)
      reader_class = double("reader class")
      format = double("format", reader: reader_class)

      allow(RDF::Format).to receive(:for).with(content_type: "application/ld+json").and_return(format)
      allow(reader_class).to receive(:new).and_return(first_reader)
      allow(first_reader).to receive(:size).and_raise(RDF::ReaderError, "bad RDF")

      described_class.parse_rdf(meta, String.new('{ "@context": {} }'), "application/ld+json")

      expect(meta.comments.join).to include("Linked Data was malformed")
    end

    it "records unexpected RDF parsing failures" do
      first_reader = double("first reader", size: 1)
      reader_class = double("reader class")
      format = double("format", reader: reader_class)

      allow(RDF::Format).to receive(:for).with(content_type: "application/ld+json").and_return(format)
      allow(reader_class).to receive(:new).and_return(first_reader)
      allow(first_reader).to receive(:size).and_raise(RuntimeError, "boom")

      described_class.parse_rdf(meta, String.new('{ "@context": {} }'), "application/ld+json")

      expect(meta.comments.join).to include("An unknown error occurred")
    end
  end

  describe ".parse_xml" do
    it "converts XML into metadata hash values" do
      expect(described_class.parse_xml(meta, "<root><name>dataset</name></root>")).to eq({})
      expect(meta.comments.join).to include("XML is being converted")
    end
  end

  describe ".parse_link_body_headers" do
    it "extracts supported metadata links and resolves relative hrefs" do
      html = <<~HTML
        <html><head>
          <link rel="alternate" type="application/ld+json" href="/meta.jsonld">
          <link rel="describedby" type="text/xml" href="metadata.xml">
          <link rel="alternate" type="text/css" href="/style.css">
        </head></html>
      HTML

      expect(described_class.parse_link_body_headers("https://example.org/page", html)).to eq(
        ["https://example.org/meta.jsonld", "https://example.org/metadata.xml"]
      )
    end

    it "leaves hrefs unchanged when base URI parsing or joining fails" do
      html = '<html><head><link rel="alternate" type="application/json" href="http://[bad"></head></html>'

      expect(described_class.parse_link_body_headers("not a valid uri", html)).to eq(["http://[bad"])
      expect(described_class.parse_link_body_headers("https://example.org/page", html)).to eq(["http://[bad"])
    end
  end

  describe ".deep_dive_values" do
    it "collects values from nested hashes" do
      expect(described_class.deep_dive_values({ a: { b: 1 }, c: 2 }, nil, [])).to eq([1, 2])
    end
  end

  describe ".deep_dive_properties" do
    it "returns [] for non-hash values" do
      expect(described_class.deep_dive_properties("value", nil, [])).to eq([])
    end

    it "collects nested key-value pairs" do
      expect(described_class.deep_dive_properties({ a: { b: 1 }, c: 2 }, :a, [])).to eq(
        [[:a, { b: 1 }], [:b, 1], [:c, 2]]
      )
    end
  end

  describe ".figure_out_type" do
    it "returns nil values when content type is absent or unknown" do
      expect(described_class.figure_out_type({})).to eq([nil, nil])
      expect(described_class.figure_out_type(content_type: "application/octet-stream")).to eq([nil, nil])
    end

    it "identifies known content types" do
      expect(described_class.figure_out_type(content_type: "application/ld+json; charset=utf-8")).to eq(
        ["jsonld", "application/ld+json"]
      )
      expect(described_class.figure_out_type(content_type: "application/json")).to eq(["json", "application/json"])
      expect(described_class.figure_out_type(content_type: "text/plain")).to eq(["text", "text/plain"])
      expect(described_class.figure_out_type(content_type: "text/xml")).to eq(["xml", "text/xml"])
      expect(described_class.figure_out_type(content_type: "text/html")).to eq(["html", "text/html"])
    end
  end

  describe ".fetch" do
    before do
      allow(FAIRChampionHarvester::Cache).to receive(:checkCache).and_return(nil)
      allow(FAIRChampionHarvester::Cache).to receive(:writeToCache)
      allow(FAIRChampionHarvester::Cache).to receive(:writeErrorToCache)
    end

    it "returns false for cached errors" do
      allow(FAIRChampionHarvester::Cache).to receive(:checkCache).and_return(["ERROR", nil, ["https://example.org"]])

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to be(false)
    end

    it "returns cached headers and body" do
      allow(FAIRChampionHarvester::Cache).to receive(:checkCache).and_return([{ content_type: "text/plain" }, "body", "https://example.org/final"])

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to eq([{ content_type: "text/plain" }, "body"])
      expect(meta.finalURI).to include("https://example.org/final")
    end

    it "fetches, caches, and returns successful responses" do
      http_chain(http_response(success: true, headers: { content_type: "text/plain" }, body: "ok"))

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to eq([{ content_type: "text/plain" }, "ok"])
      expect(FAIRChampionHarvester::Cache).to have_received(:writeToCache)
      expect(meta.finalURI).to include("https://example.org/final")
    end

    it "caches HTTP error responses" do
      http_chain(http_response(success: false, status: "404 Not Found"))

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to be(false)
      expect(FAIRChampionHarvester::Cache).to have_received(:writeErrorToCache)
      expect(meta.comments.join).to include("HTTP error")
    end

    it "caches HTTP library failures" do
      http_chain(HTTP::Error.new("network failed"))

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to be(false)
      expect(FAIRChampionHarvester::Cache).to have_received(:writeErrorToCache)
      expect(meta.comments.join).to include("network failed")
    end

    it "caches unexpected failures" do
      http_chain(RuntimeError.new("boom"))

      expect(described_class.fetch(guid: "https://example.org", meta: meta)).to be(false)
      expect(FAIRChampionHarvester::Cache).to have_received(:writeErrorToCache)
      expect(meta.comments.join).to include("boom")
    end
  end

  describe ".simplefetch" do
    it "returns headers and body for successful responses" do
      http_chain(http_response(success: true, headers: { content_type: "text/plain" }, body: "ok"))

      expect(described_class.simplefetch("https://example.org")).to eq([{ content_type: "text/plain" }, "ok"])
    end

    it "returns false for HTTP error responses" do
      http_chain(http_response(success: false, status: "404 Not Found"))

      expect(described_class.simplefetch("https://example.org")).to be(false)
    end

    it "returns false for HTTP library failures" do
      http_chain(HTTP::Error.new("network failed"))

      expect(described_class.simplefetch("https://example.org")).to be(false)
    end

    it "returns false for unexpected failures" do
      http_chain(RuntimeError.new("boom"))

      expect(described_class.simplefetch("https://example.org")).to be(false)
    end
  end
end
