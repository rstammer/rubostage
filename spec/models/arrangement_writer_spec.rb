require "rails_helper"

RSpec.describe ArrangementWriter do
  let(:sheet) do
    SongSheet.from_h(
      "title" => "Starlight", "artist" => "Muse", "key" => "B", "bpm" => 122,
      "sections" => [{"name" => "Verse", "bars" => [["B"], ["C#m"]]}],
      "form" => ["Verse"]
    )
  end

  let(:client) do
    Class.new do
      attr_reader :prompt

      def call(prompt)
        @prompt = prompt
        {"sounds" => {"bass" => "tb303"}, "sections" => {}}.to_json
      end
    end.new
  end

  it "asks for an arrangement of the sheet and reads it" do
    arrangement = described_class.new(client: client).call(sheet)
    expect(arrangement.sounds[:bass]).to eq(:tb303)
    expect(client.prompt).to include("Starlight", "Muse", "122", "Verse", "B | C#m")
  end

  it "offers the groove styles and guitar parts it can play" do
    described_class.new(client: client).call(sheet)
    expect(client.prompt).to include("halftime", "shuffle", "four_floor", "palm", "power")
  end

  it "asks for original parts, not a transcription of the record" do
    described_class.new(client: client).call(sheet)
    expect(client.prompt).to match(/own patterns/i)
    expect(client.prompt).to match(/not a transcription/i)
  end

  it "passes on a wish for the arrangement" do
    described_class.new(client: client).call(sheet, wish: "ruhiger, Reggae im Refrain")
    expect(client.prompt).to include("ruhiger, Reggae im Refrain")
  end

  it "asks for no wish when there is none" do
    described_class.new(client: client).call(sheet, wish: " ")
    expect(client.prompt).not_to match(/wish/i)
  end

  it "names no band for a song of one's own" do
    own = SongSheet.from_h(sheet.to_h.merge("title" => "Rahmersee", "artist" => ""))
    described_class.new(client: client).call(own)
    expect(client.prompt).to include("Rahmersee, the busker's own song")
    expect(client.prompt).not_to include(" by ,")
  end

  it "tells how long a bar is when it is not four beats" do
    half = SongSheet.from_h(sheet.to_h.merge("beats" => 2))
    described_class.new(client: client).call(half)
    expect(client.prompt).to include("2 beats per entry", "run on across")
  end

  it "asks for twelve-step patterns and three-four grooves for a song in three" do
    waltz = SongSheet.from_h(sheet.to_h.merge("beats" => 3))
    described_class.new(client: client).call(waltz)
    expect(client.prompt).to include("one bar of 3/4 per entry", "12 characters each", "waltz", '"comp": "x...x.x.x.x."')
    expect(client.prompt).not_to include("16 characters", "four_floor")
  end
end
