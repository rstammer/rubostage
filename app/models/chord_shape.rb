# How a chord is fingered on the guitar: one fret per string, low string
# first, nil for a string that is not played. The usual open chords come
# from a fixed list, the way a songbook prints them; anything else is worked
# out on the fretboard, preferring open strings that ring, a low position and
# few fingers.
class ChordShape
  # Standard tuning only: in another tuning the same fingers make other notes.
  STOCK = {
    "C" => "x32010", "D" => "xx0232", "E" => "022100", "F" => "133211", "G" => "320003", "A" => "x02220",
    "Cm" => "x35543", "Dm" => "xx0231", "Em" => "022000", "Fm" => "133111", "Gm" => "355333", "Am" => "x02210",
    "Bm" => "x24432", "B" => "x24442",
    "C7" => "x32310", "D7" => "xx0212", "E7" => "020100", "G7" => "320001", "A7" => "x02020", "B7" => "x21202",
    "Dm7" => "xx0211", "Em7" => "022030", "Am7" => "x02010",
    "Cmaj7" => "x32000", "Dmaj7" => "xx0222", "Fmaj7" => "xx3210", "Gmaj7" => "320002", "Amaj7" => "x02120",
    "Cadd9" => "x32030", "Dsus2" => "xx0230", "Dsus4" => "xx0233", "Asus2" => "x02200", "Asus4" => "x02230",
    "Esus4" => "022200"
  }.freeze

  MAX_FRET = 12
  MAX_SPAN = 3
  FINGERS = 4

  attr_reader :frets

  def self.for(chord, tuning: "standard")
    if tuning.to_s == "standard"
      stock = STOCK[chord.text]
      return parse(stock) if stock
      return power(chord) if chord.intervals == [0, 7] && chord.bass == chord.root
    end

    Search.new(chord, Tab::TUNINGS.fetch(tuning.to_s)).best
  end

  # Root, fifth and octave on three neighbouring strings, rooted on the low
  # E, A or D string, wherever that sits lowest on the neck.
  def self.power(chord)
    open = Tab::TUNINGS.fetch("standard")
    string, fret = (0..2).map { |s| [s, (chord.root - open[s]) % 12] }.min_by { |s, f| [f, s] }
    frets = Array.new(6)
    frets[string] = fret
    frets[string + 1] = fret + 2
    frets[string + 2] = fret + 2 + ((string + 2 == 4) ? 1 : 0)
    new(frets)
  end

  def self.parse(text)
    new(text.chars.map { |c| (c == "x") ? nil : c.to_i })
  end

  def initialize(frets)
    @frets = frets
  end

  # The fret the diagram starts at: the nut for a shape in the first frets,
  # otherwise the lowest fret pressed.
  def base_fret
    pressed = frets.compact.select(&:positive?)
    (pressed.empty? || pressed.max <= 4) ? 1 : pressed.min
  end

  def to_s
    frets.map { |fret| fret.nil? ? "x" : fret.to_s }.join
  end

  # Tries every way to finger the chord with its bass note on the lowest
  # string that sounds and keeps the one that is easiest to play.
  class Search
    def initialize(chord, open_strings)
      @chord = chord
      @open = open_strings
      @classes = chord.pitch_classes
      fifth = (chord.root + 7) % 12
      # A full chord of four or more notes may leave out its fifth.
      @needed = (@classes.size >= 4) ? @classes - [fifth] : @classes
    end

    def best
      found = []
      @open.each_index do |bass_string|
        (0..MAX_FRET).each do |fret|
          next unless (@open[bass_string] + fret) % 12 == @chord.bass

          start = Array.new(bass_string) + [fret]
          extend(start, found)
        end
      end
      frets = found.min_by { |frets| score(frets) }
      ChordShape.new(frets) if frets
    end

    private

    def extend(frets, found)
      if frets.size == @open.size
        found << frets if playable?(frets)
        return
      end

      string = frets.size
      options(string).each do |fret|
        nxt = frets + [fret]
        extend(nxt, found) if span_ok?(nxt)
      end
    end

    def options(string)
      [nil] + (0..MAX_FRET).select { |fret| @classes.include?((@open[string] + fret) % 12) }
    end

    def span_ok?(frets)
      pressed = frets.compact.select(&:positive?)
      pressed.empty? || pressed.max - pressed.min <= MAX_SPAN
    end

    def sounding(frets)
      @open.zip(frets).filter_map { |open, fret| ((open + fret) % 12) if fret }
    end

    def playable?(frets)
      (@needed - sounding(frets)).empty? && fingers(frets) <= FINGERS
    end

    # A finger per pressed note, except that a barre across the lowest fret
    # takes all of its notes with one, as long as no open string rings
    # inside it.
    def fingers(frets)
      pressed = frets.each_with_index.select { |fret, _| fret&.positive? }
      return pressed.size if pressed.size <= FINGERS

      low = pressed.map(&:first).min
      from = pressed.find { |fret, _| fret == low }.last
      # The barre runs from its lowest string up: nothing below it can be
      # pressed and nothing inside it can ring open.
      return pressed.size if pressed.any? { |_, string| string < from } || frets[from..].include?(0)

      1 + pressed.count { |fret, _| fret > low }
    end

    def score(frets)
      played = frets.drop_while(&:nil?)
      pressed = played.compact.select(&:positive?)
      inner_mutes = played.reverse.drop_while(&:nil?).count(&:nil?)
      top_mutes = played.reverse.take_while(&:nil?).size
      position = pressed.min || 0
      span = pressed.empty? ? 0 : pressed.max - pressed.min

      fingers(frets) + span + position * 1.5 + inner_mutes * 3 + top_mutes * 1.5 -
        played.compact.size * 1.5 - played.count(0) * 0.5 +
        ((@classes - sounding(frets)).empty? ? 0 : 2)
    end
  end
end
