# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::URL do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }
  let(:guid) { "https://example.org/resource" }

  def stub_resolution(parser:, content_type:, body: "body", final_uri: "https://example.org/final")
    meta.finalURI << final_uri

    allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{ content_type: content_type }, body])
    allow(FAIRChampionHarvester::Core).to receive(:parse_link_http_headers).and_return([])
    allow(FAIRChampionHarvester::Core).to receive(:parse_link_body_headers).and_return([])
    allow(FAIRChampionHarvester::Core).to receive(:figure_out_type).and_return([parser, content_type])
  end

  describe ".resolve_url" do
    it "dispatches text responses to the text parser" do
      stub_resolution(parser: "text", content_type: "text/plain")
      allow(FAIRChampionHarvester::Core).to receive(:parse_text)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Core).to have_received(:parse_text).with(meta, "body")
      expect(meta.comments.join).to include("parsing as plaintext")
    end

    it "passes trig content type through to the RDF parser" do
      stub_resolution(parser: "triples", content_type: "application/trig")
      allow(FAIRChampionHarvester::Core).to receive(:parse_rdf)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Core).to have_received(:parse_rdf).with(meta, "body", "application/trig")
    end

    it "uses the original GUID for HTML parsing when the final URI is not absolute" do
      stub_resolution(parser: "html", content_type: "text/html", final_uri: "relative-final")
      allow(FAIRChampionHarvester::Extruct).to receive(:do_extruct)
      allow(FAIRChampionHarvester::Distiller).to receive(:do_distiller)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Extruct).to have_received(:do_extruct).with(
        meta,
        guid,
        content_type: "text/html",
        body_prefix: "body"
      )
      expect(FAIRChampionHarvester::Distiller).to have_received(:do_distiller).with(meta, "body")
    end

    it "dispatches XML responses to the XML parser" do
      stub_resolution(parser: "xml", content_type: "text/xml")
      allow(FAIRChampionHarvester::Core).to receive(:parse_xml)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Core).to have_received(:parse_xml).with(meta, "body")
    end

    it "falls back to embedded metadata extractors for unknown content" do
      stub_resolution(parser: nil, content_type: "application/octet-stream", final_uri: "relative-final")
      allow(FAIRChampionHarvester::Tika).to receive(:do_tika)
      allow(FAIRChampionHarvester::Distiller).to receive(:do_distiller)
      allow(FAIRChampionHarvester::Extruct).to receive(:do_extruct)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Tika).to have_received(:do_tika).with(meta, "body")
      expect(FAIRChampionHarvester::Distiller).to have_received(:do_distiller).with(meta, "body")
      expect(FAIRChampionHarvester::Extruct).to have_received(:do_extruct).with(
        meta,
        guid,
        content_type: "application/octet-stream",
        body_prefix: "body"
      )
      expect(meta.comments.join).to include("parser could not be found")
    end

    it "uses the absolute final URI for unknown content extraction" do
      stub_resolution(parser: nil, content_type: "application/octet-stream", final_uri: "https://example.org/final")
      allow(FAIRChampionHarvester::Tika).to receive(:do_tika)
      allow(FAIRChampionHarvester::Distiller).to receive(:do_distiller)
      allow(FAIRChampionHarvester::Extruct).to receive(:do_extruct)

      described_class.resolve_url(guid: guid, meta: meta)

      expect(FAIRChampionHarvester::Extruct).to have_received(:do_extruct).with(
        meta,
        "https://example.org/final",
        content_type: "application/octet-stream",
        body_prefix: "body"
      )
    end
  end
end
