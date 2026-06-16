# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Distiller do
  let(:meta) { FAIRChampionHarvester::MetadataObject.new }

  describe ".do_distiller" do
    it "parses distiller output as JSON-LD when the result contains an @context" do
      result = String.new('{ "@context": "https://schema.org", "@type": "Dataset" }')

      expect(Open3).to receive(:capture3).with(
        a_string_matching(
          %r{\ALANG=en_US\.UTF-8 .* serialize --input-format rdfa --output-format jsonld .+}
        )
      ).and_return([result, "", instance_double(Process::Status)])

      expect(FAIRChampionHarvester::Core).to receive(:parse_rdf).with(
        meta,
        result,
        "application/ld+json"
      )

      described_class.do_distiller(meta, String.new("<html><body>metadata</body></html>"))

      expect(meta.comments).to include("INFO: The Distiller found parseable data.  Parsing as RDF\n")
    end
  end
end
