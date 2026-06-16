# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Tika do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  before do
    described_class.instance_variable_set(:@seen_digests, Set.new)
  end

  describe ".do_tika" do
    it "skips duplicate bodies" do
      digest = Digest::SHA256.hexdigest("same body")
      described_class.instance_variable_set(:@seen_digests, Set[digest])

      described_class.do_tika(meta, "same body")

      expect(meta.comments.join).to include("identical content already parsed")
    end

    it "records curl failures" do
      status = instance_double(Process::Status, success?: false, exitstatus: 7)

      allow(Open3).to receive(:capture3).and_return(["", "connection failed", status])

      described_class.do_tika(meta, "body")

      expect(meta.comments.join).to include("Tika curl call failed")
      expect(meta.comments.join).to include("connection failed")
    end

    it "parses successful Tika output" do
      status = instance_double(Process::Status, success?: true)

      allow(Open3).to receive(:capture3).and_return(["<xml />", "", status])
      allow(described_class).to receive(:parse_tika_output)

      described_class.do_tika(meta, "body")

      expect(described_class).to have_received(:parse_tika_output).with(meta, "<xml />")
      expect(meta.comments.join).to include("response from Apache Tika is being parsed")
    end
  end

  describe ".parse_tika_output" do
    it "returns early for non-XML output" do
      described_class.parse_tika_output(meta, "not xml")

      expect(meta.comments.join).to include("Tika parser expected XML")
    end

    it "extracts RDF/XML and merges statements" do
      output = <<~XML
        <root>
          <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
            <rdf:Description rdf:about="https://example.org/subject">
              <rdf:value>object</rdf:value>
            </rdf:Description>
          </rdf:RDF>
        </root>
      XML

      described_class.parse_tika_output(meta, output)

      expect(meta.graph.statements.to_a).not_to be_empty
      expect(meta.comments.join).to include("Tika executed successfully")
    end
  end
end
