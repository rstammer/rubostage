# Chord boxes as a songbook prints them: six strings standing, the low one
# on the left, four frets down from the nut (or from a fret number when the
# shape sits further up), a dot per pressed note, a ring over an open string
# and a cross over one that is not played. Drawn in currentColor so they sit
# on the grille as well as on the sheet.
module ChordDiagramsHelper
  STRING_X = (0...6).map { |i| 8 + i * 8 }
  TOP = 14
  FRET_GAP = 12
  FRETS = 4

  def chord_diagram(chord, shape, css: "w-14")
    base = shape.base_fret
    parts = []
    STRING_X.each { |x| parts << %(<line x1="#{x}" y1="#{TOP}" x2="#{x}" y2="#{TOP + FRETS * FRET_GAP}"/>) }
    (0..FRETS).each do |i|
      y = TOP + i * FRET_GAP
      parts << %(<line x1="#{STRING_X.first}" y1="#{y}" x2="#{STRING_X.last}" y2="#{y}"/>)
    end
    parts << if base == 1
      %(<rect x="#{STRING_X.first - 0.75}" y="#{TOP - 3}" width="#{STRING_X.last - STRING_X.first + 1.5}" height="3" fill="currentColor" stroke="none"/>)
    else
      %(<text x="#{STRING_X.last + 4}" y="#{TOP + FRET_GAP * 0.5 + 3.5}" font-size="10" fill="currentColor" stroke="none">#{base}</text>)
    end
    shape.frets.each_with_index do |fret, string|
      x = STRING_X[string]
      if fret.nil?
        parts << %(<path d="M#{x - 2.5} 3.5l5 5M#{x + 2.5} 3.5l-5 5"/>)
      elsif fret.zero?
        parts << %(<circle cx="#{x}" cy="6" r="2.6" fill="none"/>)
      else
        y = TOP + (fret - base + 0.5) * FRET_GAP
        parts << %(<circle cx="#{x}" cy="#{y}" r="3.4" fill="currentColor" stroke="none"/>)
      end
    end
    tag.svg(parts.join.html_safe, viewBox: "0 0 #{STRING_X.last + 16} #{TOP + FRETS * FRET_GAP + 2}",
      class: css, fill: "none", stroke: "currentColor", "stroke-width": 1.2,
      role: "img", aria: {label: "Griff #{chord}: #{shape}"})
  end
end
