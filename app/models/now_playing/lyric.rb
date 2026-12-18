# The line of the lyrics that is sung right now, cut into pieces at its
# chords, and the lines that come after it, so the singer sees what is coming.
class NowPlaying::Lyric
  AHEAD = 4

  attr_reader :line, :pieces, :upcoming

  def initialize(line, pieces, upcoming)
    @line = line
    @pieces = pieces
    @upcoming = upcoming
  end
end
