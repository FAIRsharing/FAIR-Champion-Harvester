# frozen_string_literal: true

RSpec.describe FAIRChampionHarvester::FAIRsharing do
  it "returns the configured FAIRsharing key location" do
    fairsharing = described_class.new(fairsharing_key_location: "/tmp/fairsharing.key")

    expect(fairsharing.fairsharing_key).to eq("/tmp/fairsharing.key")
  end
end
