# One stanza of the lyrics: its lines, each with the chords written over it.
class LyricSheet::Stanza
  attr_reader :lines

  # A line of chords belongs to the line of words under it; with no words
  # under it, it stands as a line without words.
  def self.read(rows)
    lines = []
    waiting = nil
    rows.each do |row|
      if chords?(row)
        lines << LyricSheet::Line.new("", waiting) if waiting
        waiting = positions(row)
      else
        lines << LyricSheet::Line.new(row, waiting || [])
        waiting = nil
      end
    end
    lines << LyricSheet::Line.new("", waiting) if waiting
    new(lines)
  end

  def self.chords?(row)
    words = row.split
    words.any? && words.all? { |word| chord?(word) }
  end

  def self.chord?(word)
    ChordSymbol.parse(word)
    true
  rescue ChordSymbol::Invalid
    false
  end

  # [[column, chord], …]
  def self.positions(row)
    row.enum_for(:scan, /\S+/).map { [Regexp.last_match.begin(0), Regexp.last_match[0]] }
  end

  def initialize(lines)
    @lines = lines
  end

  # Where the stanza is while the chord at this position of its section
  # sounds: [line, chord within the line]. beats holds the beats of every
  # chord of the section.
  #
  # When the chords written over the lines are as many as the section plays,
  # each line lasts for its own. Otherwise the lines share the section's time
  # evenly and no chord within the line is known.
  def at(position, beats)
    counts = lines.map { |line| line.chords.size }
    if counts.all?(&:positive?) && counts.sum == beats.size
      start = 0
      counts.each_with_index do |count, index|
        return [index, position - start] if position < start + count

        start += count
      end
    end
    [[beats.first(position).sum * lines.size / beats.sum, lines.size - 1].min, nil]
  end
end
