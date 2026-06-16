# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester do
  it "has a version number" do
    expect(FairChampionHarvester::VERSION).not_to be_nil
  end

  describe FAIRChampionHarvester::Extruct do
    describe ".make_ora_jsonld_urls_absolute!" do
      it "prepends the ORA host to relative JSON-LD url values from ORA pages" do
        jsonld = [
          {
            "isPartOf" => [
              {
                "@type" => "CreativeWork",
                "url" => "/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44"
              }
            ]
          }
        ]

        described_class.make_ora_jsonld_urls_absolute!(jsonld, "https://ora.ox.ac.uk/objects/uuid:abc")

        expect(jsonld.first["isPartOf"].first["url"]).to eq(
          "https://ora.ox.ac.uk/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44"
        )
      end

      it "leaves relative JSON-LD url values untouched for non-ORA pages" do
        jsonld = [{ "url" => "/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44" }]

        described_class.make_ora_jsonld_urls_absolute!(jsonld, "https://example.org/page")

        expect(jsonld.first["url"]).to eq("/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44")
      end

      it "does not rewrite already absolute or protocol-relative URLs" do
        jsonld = [
          {
            "url" => [
              "https://example.org/object",
              "//cdn.example.org/object",
              "/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44"
            ]
          }
        ]

        described_class.make_ora_jsonld_urls_absolute!(jsonld, "https://ora.ox.ac.uk/page")

        expect(jsonld.first["url"]).to eq([
          "https://example.org/object",
          "//cdn.example.org/object",
          "https://ora.ox.ac.uk/objects/uuid:7f161a34-1d6c-40aa-9539-847a4ff00f44"
        ])
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Integration tests — live network calls
  # ---------------------------------------------------------------------------
  describe "live resolution", :live do
    before(:context) do
      # Clear stale error cache files so previous failures don't poison this run
      Dir.glob("/tmp/*_error").each { |f| File.delete(f) }
    end

    subject(:meta) { FAIRChampionHarvester::Core.resolveit("https://fairsharing.org/1547") }

    it "returns a MetadataObject" do
      expect(meta).to be_a(FAIRChampionHarvester::MetadataObject)
    end

    it "identifies the GUID as a URI" do
      expect(meta.guidtype).to eq("uri")
    end

    it "does not raise an undefined `url` variable error" do
      bad = meta.comments.select { |c| c.include?("undefined local variable or method") }
      expect(bad).to be_empty, "Got unexpected NameError(s):\n#{bad.join}"
    end

    it "follows at least one describedby Link header" do
      followed = meta.comments.select { |c| c.include?("being followed") }
      expect(followed).not_to be_empty
    end

    it "accumulates response bodies" do
      expect(meta.full_response).not_to be_empty
    end

    it "records a final resolved URI" do
      expect(meta.finalURI).not_to be_empty
    end
  end
end
