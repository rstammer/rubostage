# The line of the lyrics that is sung right now, cut into pieces at its
# chords, and the line that comes after it.
class NowPlaying::Lyric
  attr_reader :line, :pieces, :following

  def initialize(line, pieces, following)
    @line = line
    @pieces = pieces
    @following = following
  end
end
