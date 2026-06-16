# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Extruct do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }
  let(:status) { instance_double(Process::Status) }

  describe ".do_extruct" do
    it "skips binary content types" do
      described_class.do_extruct(meta, "https://example.org/file.pdf", content_type: "application/pdf")

      expect(meta.comments.join).to include("binary content-type")
    end

    it "skips binary response bodies" do
      described_class.do_extruct(meta, "https://example.org/file", body_prefix: "%PDF-1.7")

      expect(meta.comments.join).to include("binary file signature")
    end

    it "records extruct failures and value errors" do
      allow(Open3).to receive(:capture3).and_return(
        ["", "Failed to extract metadata\nValueError: bad markup\n", status]
      )

      described_class.do_extruct(meta, "https://example.org/page")

      expect(meta.comments.join).to include("extruct threw an error Failed to extract metadata")
      expect(meta.comments.join).to include("extruct error was ValueError: bad markup")
    end

    it "records non-parseable JSON output" do
      allow(Open3).to receive(:capture3).and_return(["", "  {not-json", status])

      described_class.do_extruct(meta, "https://example.org/page")

      expect(meta.comments.join).to include("found non-parseable data")
    end

    it "records when extruct finds no parseable data" do
      allow(Open3).to receive(:capture3).and_return(["", "plain text", status])

      described_class.do_extruct(meta, "https://example.org/page")

      expect(meta.comments.join).to include("failed to find parseable data")
    end
  end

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

  describe ".make_url_value_absolute" do
    it "returns non-string, non-array values unchanged" do
      value = { "id" => 1 }

      expect(described_class.make_url_value_absolute(value)).to equal(value)
    end
  end
end
