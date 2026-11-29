require "rails_helper"

RSpec.describe LyricSheet do
  let(:text) do
    <<~TEXT
         G          C
      We wish you a merry Christmas,
            C     D7  G
      and a happy New Year!

      Good tidings we bring
    TEXT
  end

  let(:sheet) { described_class.parse(text) }

  it "reads a stanza per paragraph and a line per line of text" do
    expect(sheet.stanzas.map { |stanza| stanza.lines.map(&:text) }).to eq(
      [["We wish you a merry Christmas,", "and a happy New Year!"], ["Good tidings we bring"]]
    )
  end

  it "takes a line of nothing but chords as the chords of the line under it, each at its column" do
    expect(sheet.stanzas.first.lines.map(&:chords)).to eq([[[3, "G"], [14, "C"]], [[6, "C"], [12, "D7"], [16, "G"]]])
    expect(sheet.stanzas.last.lines.first.chords).to eq([])
  end

  it "gives the text without the chords, for reading" do
    expect(sheet.text_stanzas).to eq(["We wish you a merry Christmas,\nand a happy New Year!", "Good tidings we bring"])
  end

  it "does not take words for chords" do
    lines = described_class.parse("Ding dong! merrily on high\nE Dur ist schön").stanzas.first.lines
    expect(lines.map(&:text)).to eq(["Ding dong! merrily on high", "E Dur ist schön"])
  end

  it "keeps chords that have no line under them as a line without words" do
    lines = described_class.parse("G  C\n\nD  G\nla la").stanzas.map(&:lines)
    expect(lines.first.map { |line| [line.text, line.chords] }).to eq([["", [[0, "G"], [3, "C"]]]])
  end

  it "is empty without text" do
    expect(described_class.parse(nil)).to be_empty
    expect(described_class.parse(" \n ")).to be_empty
    expect(sheet).not_to be_empty
  end

  describe "a line in pieces" do
    let(:line) { sheet.stanzas.first.lines.first }

    it "cuts the words where the chords stand, the words before the first chord on their own" do
      expect(line.segments.map { |piece| [piece.chord, piece.text] }).to eq(
        [[nil, "We "], ["G", "wish you a "], ["C", "merry Christmas,"]]
      )
    end

    it "takes other names for its chords and marks the one that sounds" do
      pieces = line.segments(names: %w[G C/E], sounding: 1)
      expect(pieces.map { |piece| [piece.chord, piece.sounding] }).to eq([[nil, false], ["G", false], ["C/E", true]])
    end

    it "sets a chord past the end of the words on a piece without words" do
      late = described_class.parse("G        D\nla la").stanzas.first.lines.first
      expect(late.segments.map { |piece| [piece.chord, piece.text] }).to eq([["G", "la la"], ["D", ""]])
    end
  end

  describe "finding the line that plays" do
    let(:stanza) { sheet.stanzas.first }

    it "goes by the chords: a line lasts as many chords as stand over it" do
      beats = [4, 4, 2, 1, 4]
      expect((0..4).map { |position| stanza.at(position, beats) }).to eq([[0, 0], [0, 1], [1, 0], [1, 1], [1, 2]])
    end

    it "shares the time evenly when the chords do not add up to the section's" do
      beats = [4, 4, 4, 4]
      expect((0..3).map { |position| stanza.at(position, beats) }).to eq([[0, nil], [0, nil], [1, nil], [1, nil]])
    end

    it "shares the time evenly when there are no chords written" do
      plain = described_class.parse("one\ntwo\nthree\nfour").stanzas.first
      expect([0, 1].map { |position| plain.at(position, [8, 8]) }).to eq([[0, nil], [2, nil]])
    end
  end
end
