require "rails_helper"

RSpec.describe Showcase do
  subject(:showcase) { described_class.new }

  it "steps through its form the way a song does, a bar per chord" do
    expect(showcase.steps.size).to eq(showcase.form.size * 4)
    expect(showcase.steps.first).to eq(part: "Strophe", position: 0, bar: 0, chord: "Am")
    expect(showcase.steps[5]).to eq(part: "Strophe", position: 1, bar: 1, chord: "F")
    expect(showcase.steps.last[:position]).to eq(showcase.form.size - 1)
  end

  it "knows how to finger every chord it shows" do
    chords = showcase.steps.map { |step| step[:chord] }.uniq
    expect(showcase.shapes.keys).to match_array(chords)
    expect(showcase.shapes.values).to all(be_a(ChordShape))
  end

  it "names its parts once, in the order they first come" do
    expect(showcase.parts).to eq(%w[Strophe Refrain])
  end

  it "has the chords of each part in a row, the way a chart prints them" do
    expect(showcase.charts).to eq("Strophe" => %w[Am F C G], "Refrain" => %w[F G Em Am])
  end

  it "plays at a tempo a reader can follow" do
    expect(showcase.bpm).to be_between(60, 120)
  end
end
