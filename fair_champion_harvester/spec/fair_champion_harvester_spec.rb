# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester do
  it "has a version number" do
    expect(FairChampionHarvester::VERSION).not_to be_nil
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
