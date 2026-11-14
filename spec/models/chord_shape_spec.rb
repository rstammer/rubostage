require "rails_helper"

RSpec.describe ChordShape do
  def shape(text, tuning: "standard") = described_class.for(ChordSymbol.parse(text), tuning: tuning)

  # The notes a shape sounds, low string first.
  def sounding(shape, tuning: "standard")
    Tab::TUNINGS.fetch(tuning).zip(shape.frets).filter_map { |open, fret| open + fret if fret }
  end

  describe "the usual open chords" do
    {
      "C" => "x32010", "G" => "320003", "D" => "xx0232", "A" => "x02220", "E" => "022100",
      "Am" => "x02210", "Em" => "022000", "Dm" => "xx0231",
      "Cmaj7" => "x32000", "Am7" => "x02010", "Dsus2" => "xx0230", "Dsus4" => "xx0233"
    }.each do |chord, frets|
      it "fingers #{chord} as #{frets}" do
        expect(shape(chord).to_s).to eq(frets)
      end
    end
  end

  describe "power chords" do
    {"E5" => "022xxx", "A5" => "x022xx", "D5" => "xx023x", "C5" => "x355xx", "G5" => "355xxx", "F#5" => "244xxx"}.each do |chord, frets|
      it "fingers #{chord} as root, fifth and octave on neighbouring strings: #{frets}" do
        expect(shape(chord).to_s).to eq(frets)
      end
    end
  end

  describe "a chord without a stock shape" do
    %w[Am9 Am7/G G6 Bbmaj7 F#m7b5 C#m Ebsus2 Abadd9].each do |chord|
      it "finds a playable shape for #{chord}" do
        found = shape(chord)
        symbol = ChordSymbol.parse(chord)
        notes = sounding(found)
        fretted = found.frets.compact.select(&:positive?)

        expect(notes.min % 12).to eq(symbol.bass)
        expect((symbol.pitch_classes - notes.map { |n| n % 12 }) - [(symbol.root + 7) % 12]).to be_empty
        expect(notes.map { |n| n % 12 } - symbol.pitch_classes).to be_empty
        expect(fretted.max - fretted.min).to be <= 3 if fretted.any?
      end
    end

    it "lets open strings ring where it can" do
      expect(shape("Am9").to_s).to eq("532000")
      expect(shape("Am7/G").to_s).to eq("302010")
    end
  end

  it "works out shapes in another tuning instead of using the stock ones" do
    found = shape("D", tuning: "drop_d")
    expect(sounding(found, tuning: "drop_d").min).to eq(38)
  end

  it "starts the diagram at the lowest fretted fret when the shape sits up the neck" do
    expect(shape("C").base_fret).to eq(1)
    high = described_class.new([nil, nil, 7, 9, 10, 9])
    expect(high.base_fret).to eq(7)
  end

  it "has no shape for something a guitar cannot finger in one hand" do
    expect(described_class.new([nil] * 6).to_s).to eq("xxxxxx")
  end
end
