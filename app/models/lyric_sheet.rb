# The lyrics as the singer pastes them in: stanzas split by empty lines, and
# over any line of words a line of nothing but chords, each standing over the
# syllable it changes on:
#
#      G          C
#   We wish you a merry Christmas,
#
# The stanzas follow the song's form, one per part in playing order, so the
# stage can show the line that is sung right now with its chords.
class LyricSheet
  attr_reader :stanzas

  def self.parse(text)
    lines = text.to_s.gsub("\t", "    ").lines.map { |line| line.chomp.rstrip }
    blocks = lines.chunk { |line| line.empty? ? :_separator : true }.map(&:last)
    new(blocks.map { |block| LyricSheet::Stanza.read(block) })
  end

  def initialize(stanzas)
    @stanzas = stanzas
  end

  def empty? = stanzas.empty?

  # The words alone, a stanza per entry, for reading along.
  def text_stanzas
    stanzas.map { |stanza| stanza.lines.map(&:text).reject(&:empty?).join("\n") }.reject(&:empty?)
  end
end
