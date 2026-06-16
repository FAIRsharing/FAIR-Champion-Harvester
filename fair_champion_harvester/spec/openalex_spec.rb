# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::OpenAlex do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  describe ".convertToOpenAlex" do
    it "converts DOI strings and DOI URLs to OpenAlex API URLs" do
      expect(described_class.convertToOpenAlex("10.1234/example")).to eq(
        ["doi", "https://api.openalex.org/works/doi:10.1234/example"]
      )
      expect(described_class.convertToOpenAlex("https://doi.org/10.1234/example")).to eq(
        ["doi", "https://api.openalex.org/works/doi:10.1234/example"]
      )
      expect(described_class.convertToOpenAlex("doi:10.1234/example")).to eq(
        ["doi", "https://api.openalex.org/works/doi:10.1234/example"]
      )
    end

    it "returns nil values for non-DOI input" do
      expect(described_class.convertToOpenAlex("not-a-doi")).to eq([nil, nil])
    end
  end

  describe ".openalex_doi" do
    it "resolves DOI input through OpenAlex without following link headers" do
      expect(FAIRChampionHarvester::URL).to receive(:resolve_url).with(
        guid: "https://api.openalex.org/works/doi:10.1234/example",
        meta: meta,
        nolinkheaders: true
      )

      expect(described_class.openalex_doi(String.new("10.1234/EXAMPLE"), meta)).to eq(meta)
      expect(meta.guidtype).to eq("doi")
      expect(meta.comments.join).to include("parsing of OpenAlex")
    end

    it "returns metadata with a warning for non-DOI input" do
      expect(FAIRChampionHarvester::URL).not_to receive(:resolve_url)

      expect(described_class.openalex_doi(String.new("not-a-doi"), meta)).to eq(meta)
      expect(meta.comments.join).to include("Was not given a DOI")
    end
  end
end
