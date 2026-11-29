require "rails_helper"

RSpec.describe SongSheet do
  let(:data) do
    {
      "title" => "Starlight",
      "artist" => "Muse",
      "key" => "B",
      "bpm" => 122,
      "sections" => [
        {"name" => "Verse", "bars" => [["B"], ["C#m"], ["G#m"], ["E"]]},
        {"name" => "Bridge", "bars" => [["G#m"], ["E"], ["B"], ["F#", "F#/A#"]]}
      ],
      "form" => ["Verse", "Verse", "Bridge", "Verse"]
    }
  end

  it "reads a sheet" do
    sheet = described_class.from_h(data)
    expect(sheet.title).to eq("Starlight")
    expect(sheet.bpm).to eq(122)
    expect(sheet.sections.map(&:name)).to eq(["Verse", "Bridge"])
    expect(sheet.form).to eq(["Verse", "Verse", "Bridge", "Verse"])
  end

  it "plays the form in order" do
    sheet = described_class.from_h(data)
    expect(sheet.played_sections.map(&:name)).to eq(["Verse", "Verse", "Bridge", "Verse"])
  end

  it "plays every section once when there is no form" do
    sheet = described_class.from_h(data.except("form"))
    expect(sheet.form).to eq(["Verse", "Bridge"])
  end

  it "pulls the JSON out of a chatty answer" do
    text = "Here you go:\n```json\n#{data.to_json}\n```\nEnjoy!"
    expect(described_class.parse(text).title).to eq("Starlight")
  end

  it "refuses an answer without JSON" do
    expect { described_class.parse("no idea") }.to raise_error(SongSheet::Invalid)
  end

  it "refuses a tempo out of range" do
    expect { described_class.from_h(data.merge("bpm" => 400)) }.to raise_error(SongSheet::Invalid, /bpm/)
  end

  it "refuses a form that names a missing section" do
    expect { described_class.from_h(data.merge("form" => ["Chorus"])) }.to raise_error(SongSheet::Invalid, /Chorus/)
  end

  it "refuses a chord it cannot read" do
    bad = data.deep_dup
    bad["sections"][0]["bars"][0] = ["Quatsch"]
    expect { described_class.from_h(bad) }.to raise_error(SongSheet::Invalid)
  end

  it "refuses more than two chords in a bar" do
    bad = data.deep_dup
    bad["sections"][0]["bars"][0] = ["B", "E", "F#"]
    expect { described_class.from_h(bad) }.to raise_error(SongSheet::Invalid, /bar/)
  end

  it "round-trips through a hash" do
    sheet = described_class.from_h(data)
    expect(described_class.from_h(sheet.to_h).to_h).to eq(sheet.to_h)
  end

  describe "an empty bar" do
    def verse(bars)
      described_class.from_h(data.merge("sections" => [{"name" => "Verse", "bars" => bars}], "form" => ["Verse"])).sections.first
    end

    it "holds the chord before it for another bar" do
      section = verse([["Am"], [], ["F", "G"]])
      expect(section.steps.map { |chord, beats| [chord.to_s, beats] }).to eq([["Am", 8], ["F", 2], ["G", 2]])
    end

    it "is also written as %" do
      expect(verse([["Am"], ["%"], ["F"]]).bars.map(&:size)).to eq([1, 0, 1])
    end

    it "holds the second half of a split bar" do
      expect(verse([["Am", "G"], []]).steps.map(&:last)).to eq([2, 6])
    end

    it "cannot open a section, there is nothing to hold" do
      expect { verse([[], ["Am"]]) }.to raise_error(SongSheet::Invalid, /Verse/)
    end

    it "shows as % in the chart and keeps its place through a hash" do
      section = verse([["Am"], [], ["F"]])
      expect(section.chart).to eq("Am | % | F")
      expect(section.to_h["bars"]).to eq([["Am"], [], ["F"]])
    end
  end

  describe "the bar" do
    it "has four beats unless the sheet says otherwise" do
      expect(described_class.from_h(data).beats).to eq(4)
    end

    it "can have two beats, so the chords change every half bar of the band" do
      sheet = described_class.from_h(data.merge("beats" => 2))
      expect(sheet.beats).to eq(2)
      expect(sheet.to_h["beats"]).to eq(2)
    end

    it "takes no other length" do
      expect { described_class.from_h(data.merge("beats" => 5)) }.to raise_error(SongSheet::Invalid, /beats/)
    end

    it "gives each chord its share of a two-beat bar" do
      sheet = described_class.from_h(data.merge("beats" => 2, "sections" => [{"name" => "Verse", "bars" => [["C"], [], ["F", "G"]]}], "form" => ["Verse"]))
      expect(sheet.sections.first.steps(sheet.beats).map(&:last)).to eq([4, 1, 1])
    end
  end

  describe "three-four time" do
    let(:waltz) { described_class.from_h(data.merge("beats" => 3)) }

    it "is a bar the sheet can have" do
      expect(waltz.beats).to eq(3)
      expect(waltz.to_h["beats"]).to eq(3)
    end

    it "has bars of twelve sixteenths and is counted in with three" do
      expect([waltz.bar_steps, waltz.count_in]).to eq([12, 3])
    end

    it "leaves the other bars at sixteen sixteenths and a count of four" do
      [4, 2].each do |beats|
        sheet = described_class.from_h(data.merge("beats" => beats))
        expect([sheet.bar_steps, sheet.count_in]).to eq([16, 4])
      end
    end

    it "gives the first of two chords in a bar two beats and the second one" do
      section = SongSheet::Section.from_h("name" => "Verse", "bars" => [["C", "D7"], ["G"]])
      expect(section.steps(3).map { |chord, beats| [chord.to_s, beats] }).to eq([["C", 2], ["D7", 1], ["G", 3]])
    end
  end
end
