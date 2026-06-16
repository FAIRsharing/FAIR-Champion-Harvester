# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::Config do
  describe ".validate_rdf_command!" do
    it "aborts when the RDF command contains echo" do
      expect(described_class).to receive(:abort).with(
        "The RDF command in the config file appears to be subject to command injection.  I will not continue"
      )

      described_class.validate_rdf_command!("echo rdf")
    end

    it "aborts when the RDF command does not end in rdf" do
      expect(described_class).to receive(:abort).with(
        "this software requires that Kelloggs Distiller tool is used. The distiller command must end in 'rdf'"
      )

      described_class.validate_rdf_command!("/usr/local/bin/not-rdf-tool")
    end

    it "accepts an RDF command ending in rdf" do
      expect(described_class).not_to receive(:abort)

      described_class.validate_rdf_command!("/usr/local/bin/rdf")
    end
  end
end
