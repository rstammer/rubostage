# A piece of a line of lyrics: the chord over it, if any, its words, and
# whether that chord is the one sounding.
class LyricSheet::Piece
  attr_reader :chord, :text, :sounding

  def initialize(chord, text, sounding)
    @chord = chord
    @text = text
    @sounding = sounding
  end
end
