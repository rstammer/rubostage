require "rails_helper"

RSpec.describe NowPlaying do
  let(:song) do
    create(:song, :ready, sheet: {
      "title" => "Starlight", "artist" => "Muse", "key" => "B", "bpm" => 122,
      "sections" => [
        {"name" => "Verse", "bars" => [["B"], ["C#m"]]},
        {"name" => "Bridge", "bars" => [["G#m", "E"]]}
      ],
      "form" => ["Verse", "Bridge"]
    })
  end

  it "names the chord, the next one and the section" do
    now = described_class.new(song, 1)
    expect(now.chord).to eq("C#m")
    expect(now.next_chord).to eq("G#m")
    expect(now.section).to eq("Verse")
  end

  it "shows the fingering of the chord that plays" do
    html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 1)})
    expect(html).to include('aria-label="Griff C#m: x42120"')
  end

  it "knows which position of the form is playing" do
    expect(described_class.new(song, 1).form_position).to eq(0)
    expect(described_class.new(song, 2).form_position).to eq(1)
  end

  it "says the ending comes after the last chord" do
    now = described_class.new(song, 3)
    expect(now.chord).to eq("E")
    expect(now.next_chord).to eq("Schluss")
  end

  it "knows when the song has ended" do
    now = described_class.new(song, -1)
    expect(now).to be_finished
    expect(now.chord).to be_nil
  end

  it "renders a panel that marks the chord and the form position" do
    html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 2)})
    expect(html).to include("G#m", "dann", "E", "Bridge", "#chord-1-0", "#form-1")
  end

  # Turbo keeps a permanent element even when a stream replaces it by id, so
  # the panel must not be permanent itself or it never changes.
  it "renders a panel that streams can replace" do
    html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 2)})
    expect(html).not_to include("data-turbo-permanent")
  end

  it "renders the ending" do
    html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, -1)})
    expect(html).to include("Schluss")
  end

  it "clears what was queued when a new section starts" do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to)
    described_class.broadcast(song, 2)
    expect(Turbo::StreamsChannel).to have_received(:broadcast_update_to).with(song, :now, target: "queued", html: "")
  end

  it "leaves the queue alone in the middle of a section" do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_update_to)
    described_class.broadcast(song, 1)
    expect(Turbo::StreamsChannel).not_to have_received(:broadcast_update_to)
  end

  it "counts a held chord once, the way the groove reports it" do
    song.update!(sheet: song.sheet.merge("sections" => [{"name" => "Verse", "bars" => [["B"], [], ["C#m"]]}, {"name" => "Bridge", "bars" => [["E"]]}]))
    expect(described_class.new(song, 1).chord).to eq("C#m")
  end

  describe "the line of the lyrics" do
    let(:lyrics) { "B         C#m\nfar away, this ship\n\nG#m      E\nhold you in my arms" }

    before { song.update!(lyrics: lyrics) }

    it "is the one whose chord sounds, with the chords named as on the sheet" do
      lyric = described_class.new(song, 1).lyric
      expect(lyric.line.text).to eq("far away, this ship")
      expect(lyric.pieces.map { |piece| [piece.chord, piece.text, piece.sounding] }).to eq(
        [["B", "far away, ", false], ["C#m", "this ship", true]]
      )
    end

    it "takes the stanza of the form position, and knows the lines after" do
      expect(described_class.new(song, 1).lyric.upcoming.map(&:text)).to eq(["hold you in my arms"])
      expect(described_class.new(song, 2).lyric.line.text).to eq("hold you in my arms")
      expect(described_class.new(song, 3).lyric.upcoming).to be_empty
    end

    it "looks four lines ahead, into the stanzas that follow" do
      song.update!(lyrics: "one\ntwo\n\nthree\nfour\nfive\nsix")
      expect(described_class.new(song, 0).lyric.upcoming.map(&:text)).to eq(%w[two three four five])
      expect(described_class.new(song, 1).lyric.upcoming.map(&:text)).to eq(%w[three four five six])
    end

    it "lists the lines ahead in the panel, without room for chords over lines that have none" do
      song.update!(lyrics: "one\ntwo\n\nthree\nfour\nfive\nsix")
      html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 0)})
      expect(html).to include("two", "three", "four", "five")
      expect(html).not_to include("six")
      expect(html.scan("lyric-line-bare").size).to eq(5)
    end

    it "is nothing when the lyrics have no stanza for the part, or there are none" do
      song.update!(lyrics: "far away")
      expect(described_class.new(song, 2).lyric).to be_nil
      song.update!(lyrics: nil)
      expect(described_class.new(song, 0).lyric).to be_nil
    end

    it "stands in the panel with its chords over the words, the sounding one marked, and the next line" do
      html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 1)})
      expect(html).to include("far away, ", "this ship", "lyric-chord-now", "hold you ", "in my arms")
      expect(html.scan("lyric-chord-now").size).to eq(1)
    end

    it "leaves the panel as it was for a song without lyrics" do
      song.update!(lyrics: nil)
      html = ApplicationController.render(partial: "songs/now", locals: {now: described_class.new(song, 1)})
      expect(html).not_to include("lyric-line")
    end
  end
end
