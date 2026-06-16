# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::DOI do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  describe ".resolve_doi" do
    it "resolves the DOI with primary and default accept headers" do
      allow(FAIRChampionHarvester::Core).to receive(:convertToURL).and_return(
        ["doi", "https://doi.org/10.1234/example"]
      )

      meta.finalURI << "https://publisher.example/dataset"

      expect(FAIRChampionHarvester::URL).to receive(:resolve_url).with(
        guid: "https://doi.org/10.1234/example",
        meta: meta,
        nolinkheaders: false
      ).ordered

      expect(FAIRChampionHarvester::URL).to receive(:resolve_url).with(
        guid: "https://doi.org/10.1234/example",
        meta: meta,
        nolinkheaders: false,
        headers: { "Accept" => "*/*" }
      ).ordered

      expect(FAIRChampionHarvester::Uri).to receive(:resolve_uri).with(
        "https://publisher.example/dataset",
        meta
      )

      expect(described_class.resolve_doi(String.new("10.1234/EXAMPLE"), meta)).to eq(meta)
      expect(meta.guidtype).to eq("doi")
    end
  end

  describe ".resolve_doi_to_registration_agency" do
    it "returns the registration agency from doiRA JSON" do
      expect(FAIRChampionHarvester::Core).to receive(:fetch).with(
        guid: "https://doi.org/doiRA/10.1234/example",
        headers: FAIRChampionHarvester::Utils::AcceptDefaultHeader
      ).and_return([{}, [{ "RA" => "DataCite" }].to_json])

      expect(described_class.resolve_doi_to_registration_agency(String.new("10.1234/example"), meta)).to eq(
        "DataCite"
      )
    end

    it "returns false when doiRA returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.resolve_doi_to_registration_agency(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".get_funding_information_from_crossref" do
    it "returns the first Crossref funding reference" do
      body = { "message" => { "funder" => [{ "name" => "Example Funder" }] } }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.get_funding_information_from_crossref(String.new("10.1234/example"), meta)).to eq(
        "name" => "Example Funder"
      )
    end

    it "returns false when Crossref has no funding block" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, { "message" => {} }.to_json])

      expect(described_class.get_funding_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when Crossref returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.get_funding_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".get_funding_information_from_datacite" do
    it "returns the first DataCite funding reference" do
      body = {
        "data" => {
          "attributes" => {
            "fundingReferences" => [{ "funderName" => "Example Funder" }]
          }
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.get_funding_information_from_datacite(String.new("10.1234/example"), meta)).to eq(
        "funderName" => "Example Funder"
      )
    end

    it "returns false when DataCite has no funding block" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, { "data" => {} }.to_json])

      expect(described_class.get_funding_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when DataCite returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.get_funding_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".check_affiliation_information_from_crossref" do
    it "returns true when a Crossref author has affiliation data" do
      body = {
        "message" => {
          "author" => [{ "affiliation" => [{ "name" => "Example University" }] }]
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_affiliation_information_from_crossref(String.new("10.1234/example"), meta)).to be(true)
    end

    it "returns true when a Crossref project investigator has affiliation data" do
      body = {
        "message" => {
          "author" => [],
          "project" => [
            {
              "investigator" => [{ "affiliation" => [{ "name" => "Example University" }] }],
              "lead-investigator" => []
            }
          ]
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_affiliation_information_from_crossref(String.new("10.1234/example"), meta)).to be(true)
    end

    it "returns false when Crossref has no affiliation data" do
      body = {
        "message" => {
          "author" => [{ "affiliation" => [] }],
          "project" => []
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_affiliation_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when Crossref returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.check_affiliation_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".check_affiliation_information_from_datacite" do
    it "returns true when a DataCite creator has affiliation data" do
      body = {
        "data" => {
          "attributes" => {
            "creators" => [{ "affiliation" => [{ "name" => "Example University" }] }]
          }
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_affiliation_information_from_datacite(String.new("10.1234/example"), meta)).to be(true)
    end

    it "returns false when DataCite has no affiliation data" do
      body = {
        "data" => {
          "attributes" => {
            "creators" => [{ "affiliation" => nil }]
          }
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_affiliation_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when DataCite returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.check_affiliation_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".check_license_information_from_datacite" do
    it "returns true when DataCite has rights data" do
      body = {
        "data" => {
          "attributes" => {
            "rightsList" => [{ "rights" => "CC-BY-4.0" }]
          }
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_license_information_from_datacite(String.new("10.1234/example"), meta)).to be(true)
    end

    it "returns false when DataCite has no rights data" do
      body = {
        "data" => {
          "attributes" => {
            "rightsList" => []
          }
        }
      }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_license_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when DataCite returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.check_license_information_from_datacite(String.new("10.1234/example"), meta)).to be(false)
    end
  end

  describe ".check_license_information_from_crossref" do
    it "returns true when Crossref has license data" do
      body = { "message" => { "license" => [{ "URL" => "https://example.org/license" }] } }.to_json
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, body])

      expect(described_class.check_license_information_from_crossref(String.new("10.1234/example"), meta)).to be(true)
    end

    it "returns false when Crossref has no license data" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, { "message" => {} }.to_json])

      expect(described_class.check_license_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end

    it "returns false when Crossref returns no body" do
      allow(FAIRChampionHarvester::Core).to receive(:fetch).and_return([{}, nil])

      expect(described_class.check_license_information_from_crossref(String.new("10.1234/example"), meta)).to be(false)
    end
  end
end
