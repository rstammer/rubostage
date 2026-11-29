# Edits a song after the fact: title, key, tempo, form, the chords of each
# section, how the band plays it, and the riffs tabbed in. Everything is
# checked the way a fresh song is, and nothing is stored unless all of it
# reads.
class SongEditor
  attr_reader :song, :title, :artist, :key, :bpm, :beats, :form, :tuning, :tone, :lyrics, :rows, :error

  def self.for(song)
    sheet = song.lead_sheet
    arrangement = song.full_arrangement
    riffs = song.riffs || RiffTrack.from_h({})
    rows = sheet.sections.map do |section|
      part = arrangement&.section(section.name)
      SongEditor::Row.new(
        original: section.name, name: section.name,
        chords: section.chart,
        energy: part&.energy, groove: part&.groove&.to_s, guitar: part&.guitar&.to_s,
        swing: part&.swing, fill: part&.fill || false, tab: riffs.tabs[section.name].to_s,
        bass_tab: riffs.bass_tabs[section.name].to_s
      )
    end
    new(song, {
      "title" => sheet.title, "artist" => sheet.artist, "key" => sheet.key, "bpm" => sheet.bpm, "beats" => sheet.beats,
      "form" => sheet.form.join(", "), "tuning" => riffs.tuning, "tone" => riffs.tone, "lyrics" => song.lyrics
    }, rows: rows + [SongEditor::Row.blank])
  end

  # A song written from scratch: nothing filled in but the tab settings,
  # and a few rows to start the first sections in.
  def self.blank(song)
    new(song, {"tuning" => "standard", "tone" => "crunch"}, rows: Array.new(3) { SongEditor::Row.blank })
  end

  def initialize(song, params, rows: nil)
    params = params.to_h.stringify_keys
    @song = song
    @title = params["title"].to_s.strip
    @artist = params["artist"].to_s.strip
    @key = params["key"].to_s.strip
    @bpm = params["bpm"]
    @beats = Integer(params["beats"].presence || 4, exception: false)
    @form = params["form"].to_s
    @tuning = params["tuning"].to_s
    @tone = params["tone"].to_s
    @lyrics = params["lyrics"].to_s
    @rows = rows || params["sections"].to_h.sort_by { |index, _| index.to_i }.map { |_, row| SongEditor::Row.from_params(row) }
  end

  def arranged? = song.arrangement.present?

  def save
    old_sheet = song.lead_sheet
    before = old_sheet&.structure
    sheet = build_sheet
    riffs = RiffTrack.from_h({
      "tuning" => tuning, "tone" => tone,
      "tabs" => kept_rows.to_h { |row| [row.name, row.tab] },
      "bass_tabs" => kept_rows.to_h { |row| [row.name, row.bass_tab] }
    }, sheet.bar_steps).validate!
    song.update!(
      title: sheet.title, artist: sheet.artist, key: sheet.key, bpm: sheet.bpm, sheet: sheet.to_h,
      arrangement: (build_arrangement(sheet, old_sheet).to_h if arranged?), riff_track: riffs.to_h, status: "ready",
      lyrics: lyrics.presence
    )
    song.rebuild_code!
    @swappable = sheet.structure == before
    true
  rescue SongSheet::Invalid, Arrangement::Invalid, Tab::Invalid => e
    @error = e.message
    false
  end

  # Whether the change can go into a song that is playing: the conductor
  # keeps its tempo and the length of every part, so only those may stay.
  def swappable? = @swappable == true

  private

  def kept_rows = rows.reject(&:blank?)

  def build_sheet
    SongSheet.from_h(
      "title" => title, "artist" => artist, "key" => key, "bpm" => Integer(bpm.to_s, exception: false), "beats" => beats,
      "sections" => kept_rows.map { |row| {"name" => row.name, "bars" => row.bars} },
      "form" => form.split(",").map(&:strip).reject(&:empty?)
    )
  end

  # A bar of another length has no use for the old patterns: the band starts
  # over from the patterns of the new bar and keeps energy, guitar and sounds.
  def build_arrangement(sheet, old_sheet)
    old_parts = song.arrangement["sections"].to_h
    if old_sheet && old_sheet.bar_steps != sheet.bar_steps
      old_parts = old_parts.transform_values { |part| part.to_h.except(*Arrangement::Part::PATTERNS) }
    end
    parts = kept_rows.to_h { |row| [row.name, old_parts.fetch(row.original, {}).merge(row.arrangement_fields)] }
    Arrangement.from_h(song.arrangement.merge("sections" => parts), sheet)
  end
end
