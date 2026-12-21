# The song the front door plays without a sound: a made-up sheet, stepped
# through the way a real one is, so a visitor sees what the stage shows
# while a song runs. Four chords and two parts, nobody's song.
class Showcase
  SHEET = {
    "title" => "Beispiel", "artist" => "", "key" => "Am", "bpm" => 92,
    "sections" => [
      {"name" => "Strophe", "bars" => [["Am"], ["F"], ["C"], ["G"]]},
      {"name" => "Refrain", "bars" => [["F"], ["G"], ["Em"], ["Am"]]}
    ],
    "form" => %w[Strophe Strophe Refrain Strophe Refrain]
  }.freeze

  def sheet
    @sheet ||= SongSheet.from_h(SHEET)
  end

  delegate :bpm, :beats, :form, to: :sheet

  def parts = sheet.sections.map(&:name)

  # The chords of each part in a row, by the part's name.
  def charts
    sheet.sections.to_h { |section| [section.name, chords_of(section)] }
  end

  # One step per chord, in the order of the form: the part, its place in the
  # form, the chord's place in the part and the chord.
  def steps
    @steps ||= sheet.played_sections.each_with_index.flat_map do |section, position|
      chords_of(section).each_with_index.map { |chord, bar| {part: section.name, position: position, bar: bar, chord: chord} }
    end
  end

  # How to finger each chord, by its name.
  def shapes
    @shapes ||= steps.map { |step| step[:chord] }.uniq.to_h do |text|
      [text, ChordShape.for(ChordSymbol.parse(text))]
    end
  end

  private

  def chords_of(section) = section.steps(sheet.beats).map { |chord, _beats| chord.to_s }
end
