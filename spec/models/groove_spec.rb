require "rails_helper"

RSpec.describe Groove do
  let(:sheet) do
    SongSheet.from_h(
      "title" => "Starlight", "artist" => "Muse", "key" => "B", "bpm" => 122,
      "sections" => [
        {"name" => "Verse", "bars" => [["B"], ["C#m"], ["G#m"], ["E"]]},
        {"name" => "Bridge", "bars" => [["G#m"], ["E"], ["B"], ["F#", "F#/A#"]]}
      ],
      "form" => ["Verse", "Bridge", "Verse"]
    )
  end

  let(:groove) { described_class.new(sheet, song_id: 7, osc_port: 4570) }
  let(:code) { groove.code }

  it "plays a held bar as the chord before it, twice as long" do
    held = SongSheet.from_h(sheet.to_h.merge("sections" => [{"name" => "Verse", "bars" => [["B"], [], ["E"]]}], "form" => ["Verse"]))
    expect(described_class.new(held).timeline.map { |step| [step[:chord], step[:beats]] }).to eq([["B", 8], ["E", 4]])
  end

  it "plays two-beat bars as half as long, with the patterns running on" do
    half = SongSheet.from_h(sheet.to_h.merge("beats" => 2, "sections" => [{"name" => "Verse", "bars" => [["C"], ["Am"], ["Em"], []]}], "form" => ["Verse"]))
    code = described_class.new(half).code
    expect(described_class.new(half).timeline.map { |step| step[:beats] }).to eq([2, 2, 4])
    expect(CodeCheck.problems(code)).to be_empty
  end

  describe "a bass riff" do
    let(:bass_tab) { "G|----------------|\nD|----------------|\nA|--------2-------|\nE|0-------------3-|\n" }
    let(:riffs) { RiffTrack.from_h("bass_tabs" => {"Verse" => bass_tab}) }
    let(:code) { described_class.new(sheet, riffs: riffs).code }

    it "plays in a voice of its own, and the bass line rests where it plays" do
      expect(code).to include("live_loop :bass_riff", "bass_riffs = [", "unless bass_riffs[form[pos]]")
      expect(code).not_to include("live_loop :riff ")
      expect(CodeCheck.problems(code)).to be_empty
    end

    it "lets the arranged bass rest too" do
      arranged = Arrangement.from_h({"sections" => {}}, sheet)
      code = described_class.new(sheet, arrangement: arranged, riffs: riffs).code
      expect(code.scan("unless bass_riffs[form[pos]]").size).to be >= 1
      expect(CodeCheck.problems(code)).to be_empty
    end
  end

  it "sets the tempo above the loops" do
    expect(code.index("use_bpm 122")).to be < code.index("live_loop :")
  end

  it "is code Sonic Pi will accept" do
    expect(CodeCheck.problems(code)).to be_empty
    expect(CodeCheck.problems(described_class.new(sheet).code)).to be_empty
  end

  it "plays every bar of the form, split chords two beats each" do
    expect(groove.timeline.map { |step| step[:beats] }).to eq([4, 4, 4, 4, 4, 4, 4, 2, 2, 4, 4, 4, 4])
  end

  it "puts the bass note of a slash chord in the bass" do
    bridge_end = groove.timeline[8]
    expect(bridge_end[:bass]).to eq(ChordSymbol.parse("F#/A#").bass_note)
  end

  it "writes each section once and the form as indexes into them" do
    expect(code).to include("form = [0, 1, 0]")
    expect(code.scan("# Verse: B").size).to eq(1)
  end

  it "knows where each form position starts on the stage's chord count" do
    expect(code).to include("offsets = [0, 4, 9]")
  end

  it "has drums, bass, comp and pad, all following the conductor" do
    %w[drums bass comp pad].each do |voice|
      expect(code).to match(/live_loop :#{voice} do\n  pos = sync\(:section\)\[0\]/)
    end
  end

  it "plays each pass on a thread of its own, so no voice is still sleeping when the next cue comes" do
    arranged = described_class.new(sheet, arrangement: Arrangement.from_h({"sections" => {}}, sheet), riffs: RiffTrack.from_h("bass_tabs" => {"Verse" => "G|----------------|\nD|----------------|\nA|--------2-------|\nE|0-------------3-|\n"}))
    [code, arranged.code].each do |played|
      voices = played.scan(/^live_loop :(\w+) do\n((?:  .*\n|\n)*?)end$/).to_h
      expect(voices.keys).to include("drums", "bass", "comp", "pad")
      voices.except("conductor").each do |name, body|
        expect(body).to match(/\n  in_thread do\n/), "#{name} should play its pass on a thread"
      end
    end
  end

  it "defines the conductor last, so every voice hears its first cue" do
    expect(code.rindex("live_loop")).to eq(code.index("live_loop :conductor"))
  end

  it "takes the stage's commands at the next section boundary" do
    expect(code).to include("get[:stage_cmd]", ":repeat", ":jump", ":end")
  end

  it "starts the form again at its end while the loop is on" do
    expect(code).to include("following = (get[:stage_loop] ? 0 : -1) if following >= form.length")
  end

  it "closes on the key's chord" do
    expect(code).to include("final = [#{ChordSymbol.parse("B").bass_note}, #{ChordSymbol.parse("B").voicing.inspect}]")
  end

  describe "telling the stage where it is" do
    it "sends every chord change and the ending" do
      expect(code).to include('use_osc "127.0.0.1", 4570', 'osc "/stage/step", 7, offsets[pos] + index', 'osc "/stage/step", 7, -1')
    end

    it "stays quiet about it without a song id" do
      expect(described_class.new(sheet).code).not_to include("use_osc")
    end
  end

  describe "with an arrangement" do
    let(:arrangement) do
      Arrangement.from_h({
        "sounds" => {"bass" => "tb303", "comp" => "pulse", "pad" => "dark_ambience", "distorted" => true},
        "sections" => {"Verse" => {"energy" => 3, "kick" => "x...x...x...x..."}}
      }, sheet)
    end
    let(:arranged) { described_class.new(sheet, song_id: 7, osc_port: 4570, arrangement: arrangement) }

    it "plays the arranged patterns and sounds" do
      expect(arranged.code).to include("use_synth :tb303", "use_synth :pulse", "use_synth :dark_ambience", "with_fx :distortion")
      expect(arranged.code).to include("[0, 4, 8, 12]")
    end

    it "is code Sonic Pi will accept" do
      expect(CodeCheck.problems(arranged.code)).to be_empty
      expect(CodeCheck.problems(arranged.voices_code)).to be_empty
    end

    it "plays power chords on one detuned saw through distortion" do
      expect(arranged.code).to include("use_synth :dsaw", "with_fx :distortion")
      expect(arranged.code).not_to include("pan: -0.7", "use_synth :saw\n")
    end

    it "leaves headroom at full energy" do
      expect(arranged.code).to include("levels = [0, 0.4, 0.6, 0.8]")
    end

    it "swings the offbeats with time_warp" do
      expect(arranged.code).to include("time_warp late do")
    end

    it "plays a tom fill in the last bar when a section asks for one" do
      expect(arranged.code).to include("drum_tom_hi_hard", "drum_tom_lo_hard")
    end

    it "crashes into loud sections" do
      expect(arranged.code).to include("drum_cymbal_hard")
    end

    it "counts how often a section has come round in a row, so a short one looping on is not cut up" do
      expect(arranged.code).to include("set :stage_again, 0", "cue :section, pos, get[:stage_again]")
      expect(arranged.code).to include("set :stage_again, (following >= 0 && form[following] == form[pos]) ? get[:stage_again] + 1 : 0")
    end

    it "crashes and fills on sixteen-beat phrases, not on every pass of a short section" do
      expect(arranged.code).to include("into = (cued[1] || 0) * slots / 4")
      expect(arranged.code).to include("phrase_end = slots >= 64 || (into + slots / 4) % 16 == 0")
      expect(arranged.code).to include("drum_cymbal_hard, amp: 0.5 * level if part[:energy] > 1 && into % 16 == 0")
      expect(arranged.code).to include("if part[:fill] && phrase_end && slot >= slots - 8")
    end

    it "can swap only the voices, leaving the conductor and its place in the form" do
      voices = arranged.voices_code
      expect(voices).to include("live_loop :drums", "live_loop :bass", "live_loop :comp", "live_loop :pad")
      expect(voices).not_to include("live_loop :conductor", "set :stage_next", "4.times do")
    end
  end

  describe "with riffs" do
    let(:verse_tab) do
      <<~TAB
        e|----------------|
        B|----------------|
        G|----------------|
        D|----------------|
        A|--------2-------|
        E|0-x-0-------3---|
      TAB
    end
    let(:riffs) { RiffTrack.from_h({"tone" => "clean", "tabs" => {"Verse" => verse_tab}}) }
    let(:with_riffs) { described_class.new(sheet, song_id: 7, osc_port: 4570, riffs: riffs) }

    it "writes each section's riff as its length, swing, loudness and [step, pitch, steps held]" do
      expect(with_riffs.code).to include("[16, 0, 0.6, [[0, 40, 2], [2, 40, 0], [4, 40, 8], [8, 47, 8], [12, 43, 4]]], # Verse")
      expect(with_riffs.code).to include("nil, # Bridge")
    end

    it "plays them in a voice of its own that follows the conductor" do
      expect(with_riffs.code).to match(/live_loop :riff do\n  pos = sync\(:section\)\[0\]/)
      expect(with_riffs.code).to include("use_synth :pluck")
    end

    it "plays crunchy riffs on a detuned saw through distortion" do
      crunchy = RiffTrack.from_h({"tabs" => {"Verse" => verse_tab}})
      code = described_class.new(sheet, riffs: crunchy).code
      expect(code[code.index("live_loop :riff")..]).to include("use_synth :dsaw", "with_fx :distortion")
    end

    it "swings with the arrangement" do
      arrangement = Arrangement.from_h({"sections" => {"Verse" => {"groove" => "shuffle"}}}, sheet)
      code = described_class.new(sheet, riffs: riffs, arrangement: arrangement).code
      expect(code).to include("[16, #{DrumGroove.default_swing(:shuffle)}, 0.6, [[0, 40, 2]")
    end

    it "gets as loud as the arrangement's energy for the section" do
      arrangement = Arrangement.from_h({"sections" => {"Verse" => {"energy" => 1}}}, sheet)
      code = described_class.new(sheet, riffs: riffs, arrangement: arrangement).code
      expect(code).to include("[16, 0, 0.4, [[0, 40, 2]")
    end

    it "turns crunch down after the distortion, which evens out whatever goes in" do
      crunchy = RiffTrack.from_h({"tabs" => {"Verse" => verse_tab}})
      code = described_class.new(sheet, riffs: crunchy).code
      expect(code[code.index("live_loop :riff")..]).to include("with_fx :distortion, distort: 0.8, amp: 0.3 * riff[2]")
    end

    it "plays clean riffs as loud as the section" do
      voice = with_riffs.code[with_riffs.code.index("live_loop :riff")..]
      expect(voice).to include("with_fx :reverb, room: 0.4, mix: 0.2, amp: riff[2]")
    end

    it "plays piano riffs on the piano, each note for as long as the tab holds it" do
      piano = RiffTrack.from_h({"tone" => "piano", "tabs" => {"Verse" => verse_tab}})
      code = described_class.new(sheet, riffs: piano).code
      voice = code[code.index("live_loop :riff")..]
      expect(voice).to include("use_synth :piano", "with_fx :reverb, room: 0.6, mix: 0.3, amp: riff[2]")
      expect(voice).to include("play pitch, sustain: held * 0.25, release: 0.5, amp: 0.5")
      expect(CodeCheck.problems(code)).to be_empty
    end

    it "is code Sonic Pi will accept, also when swapped in" do
      expect(CodeCheck.problems(with_riffs.code)).to be_empty
      expect(with_riffs.voices_code).to include("live_loop :riff")
    end

    it "leaves the riff voice out when there are no tabs" do
      expect(described_class.new(sheet, riffs: RiffTrack.from_h({})).code).not_to include("live_loop :riff")
    end
  end

  describe "in three-four time" do
    let(:waltz) do
      SongSheet.from_h(
        "title" => "Carol", "artist" => "Traditional", "key" => "G", "bpm" => 140, "beats" => 3,
        "sections" => [{"name" => "Verse", "bars" => [["G"], ["C"], ["C", "D7"], ["G"]]}], "form" => ["Verse"]
      )
    end

    it "gives every bar three beats" do
      expect(described_class.new(waltz).timeline.map { |step| step[:beats] }).to eq([3, 3, 2, 1, 3])
    end

    it "counts in with three clicks" do
      code = described_class.new(waltz).code
      expect(code).to include("Three clicks lead in.", "3.times do")
      expect(code).not_to include("4.times do")
    end

    it "puts the kick on the one of every bar in the plain groove" do
      code = described_class.new(waltz).code
      expect(code).to include("count % 3 == 0")
      expect(code).not_to include("count.even?")
      expect(CodeCheck.problems(code)).to be_empty
    end

    it "runs the arranged patterns in bars of twelve and phrases of four bars" do
      code = described_class.new(waltz, arrangement: Arrangement.from_h({"sections" => {}}, waltz)).code
      expect(code).to include("step = slot % 12", "into % 12 == 0", "slots >= 48")
      expect(code).not_to include("% 16")
      expect(CodeCheck.problems(code)).to be_empty
    end

    it "leaves four-four as it was" do
      code = described_class.new(sheet, arrangement: Arrangement.from_h({"sections" => {}}, sheet)).code
      expect(code).to include("Four clicks lead in.", "4.times do", "step = slot % 16", "slots >= 64")
      expect(described_class.new(sheet).code).to include("count.even?")
    end
  end
end
