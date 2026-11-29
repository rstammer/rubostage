# One line of the lyrics and the chords over it, each with the column of the
# words it stands at.
class LyricSheet::Line
  attr_reader :text, :chords

  # Words that are indented take their chords along.
  def initialize(text, chords)
    indent = text[/\A\s*/].length
    @text = text.strip
    @chords = chords.map { |column, chord| [[column - indent, 0].max, chord] }
  end

  # The line cut where its chords stand: each piece is a chord and the words
  # up to the next one. names writes the chords as the sheet has them;
  # sounding is the chord that plays right now.
  def segments(names: nil, sounding: nil)
    names ||= chords.map(&:last)
    lead = text[0...(chords.first&.first || text.length)].to_s
    pieces = lead.empty? ? [] : [LyricSheet::Piece.new(nil, lead, false)]
    chords.each_with_index do |(column, _chord), index|
      stop = chords[index + 1]&.first || text.length
      pieces << LyricSheet::Piece.new(names[index], text[column...stop].to_s, index == sounding)
    end
    pieces
  end
end
