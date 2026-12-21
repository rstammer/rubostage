# robostage

Wunschsong rein, Play-Along raus. Robin steht auf der Straße, jemand wünscht
sich einen Song, die App macht daraus sofort eine Begleitung in Sonic Pi —
**Robin singt und spielt Gitarre selbst dazu.** Die App zeigt Form und Akkorde,
keine Original-Songtexte.

Entstanden als `stage/` im Band-Repo `mcblinded` (heute `blackminded`), 2026-10-20 in ein eigenes
Repo gezogen (Historie mitgenommen). robostage ist **bandunabhängig**: Was für
blackminded-spezifisch ist, gehört ins Band-Repo `blackminded`, nicht hierher.
Die einzige Brücke ist der Song-Ordner (Einstellungen).

Hieß bis 2026-12-21 **rubostage**. Der alte Name lebt nur noch in
`SongExport::MARKS`: Dateien mit der alten Export-Markierung gelten weiter als
eigene und werden überschrieben.

## Ablauf

Der **Song-Editor** ist das Zentrum: Ein Song ist Gerüst (Tonart, Tempo,
Teile, Akkorde, Ablauf) plus optional Arrangement. Das Gerüst kommt entweder
von der KI (Wunsch, `origin: "wish"`) oder aus dem leeren Editor
(`origin: "manual"`, `/songs/new`). Startseite = Repertoire.

1. Wunsch → Claude (`Ai.writer`) → `SongSheet` (Tonart, Tempo, Form, Akkorde) → `Groove`
   spielt sofort in Sonic Pi.
2. `ArrangeSongJob` holt ein JSON-Arrangement (Klänge aus fester Liste,
   16-Step-Patterns, Energie 1–3 je Teil, Drum-Groove, Gitarrenspielweise) und
   tauscht im Laufen nur die Stimmen; der `:conductor`-Loop behält die Position.
   Beim Wunsch automatisch, sonst per „Arrangieren lassen“ / „Neu arrangieren“
   mit optionalem Wunschtext. Scheitert ein neues, bleibt das alte.
3. Sonic Pi meldet jeden Akkord per OSC an UDP 4570 (`STAGE_OSC_PORT`),
   `StepListener` schiebt es per Turbo Stream ins Lead-Sheet.
4. Befehle (Wiederholen/Weiter/Springen/Ende) greifen an Teilgrenzen,
   Tasten P/S/R/N/E/1–9. **Endlos** (Taste L) ist ein rastender Schalter:
   `set :stage_loop` im Sonic-Pi-Zustand, in der App `Player.looping`; jeder
   Start schickt ihn mit. „Schluss“ beendet auch eine Schleife.
5. Songs sind editierbar (`SongEditor`), Riffs als ASCII-Tab (`Tab`, `RiffTrack`).
   **Songtext** (`songs.lyrics`) wird im Editor hineinkopiert und links auf der
   Songseite gezeigt; bleibt bewusst in der App (nicht im Song-Ordner, nicht
   bei der KI). **Akkorde über dem Text** (`LyricSheet`): eine Zeile nur aus
   Akkorden gehört zur Textzeile darunter, Spalte = Silbe. Beim Spielen steht
   die laufende Zeile mit ihren Akkorden in „Jetzt“ (`NowPlaying#lyric`), der
   klingende Akkord invertiert, darunter die nächsten vier Zeilen
   (`NowPlaying::Lyric::AHEAD`, auch über den Absatz hinaus). Zuordnung: Absatz
   n ↔ Position n im Ablauf; in der Zeile zählt die Anzahl der Akkorde (so
   viele, wie der Teil spielt → Akkordnamen kommen vom Sheet). Geht das nicht
   auf, teilen sich die Zeilen die Zeit des Teils gleichmäßig. Links steht
   der Text ohne Akkordzeilen. Riffs:
   pro Teil per Häkchen Gitarre (6 Saiten) und/oder Bass (4 Saiten, = tiefste
   vier Gitarrensaiten −12, folgt der Stimmung). Ein Bass-Riff lässt die
   Basslinie in seinem Teil pausieren (`unless bass_riffs[form[pos]]`).
   Häkchen setzen füllt ein leeres Tab-Feld mit Saiten + leerem Takt (`reveal`).
   **Nur Text** (`songs.lyrics_focus`, Taste T, `LyricsFocusController`): rastet
   pro Song ein, für Songs, deren Akkorde sitzen und deren Text nicht. Die
   Songseite zeigt dann oben nur einen roten Streifen (Akkord, „dann“, Teil;
   eigener Rahmen `now_strip_frame`, sonst trägt Turbo das große Feld herüber)
   und darunter den ganzen Text in Spalten. Der `fit`-Controller wählt
   Spaltenzahl und Schriftgröße so, dass alles ohne Blättern und Scrollen
   ins Fenster passt und keine Zeile umbricht; die Zuordnung Absatz ↔ Ablauf
   spielt dort keine Rolle. Eingefahrene Seitenbereiche geben mehr Breite.
   **Klang der Riffs** (`RiffTrack::TONES`, `Groove::RIFF_TONES`): verzerrt,
   clean oder Piano. Piano spielt die Töne des Gitarren-Tabs auf `:piano`; so
   entsteht eine Klavierstimme mit Übergängen, die der Editor schreiben kann.
8. **WAV-Export** (`RecordSongJob`): spielt den Song einmal ohne Schleife in
   Echtzeit durch und schneidet mit (Sonic Pi kann nicht schneller rendern),
   Dauer = Einzähler + Form + 4 s Ausklang. Liegt unter
   `storage/recordings/song-<id>.wav`, Download auf der Songseite.
   Ein leerer Takt (`[]` im Sheet, `%` auf dem Chart) hält den Akkord davor;
   alles, was Akkorde zählt, geht über `Section#steps(sheet.beats)`.
   **Takt** pro Song (`sheet["beats"]`, 4, 3 oder 2). **3/4 ist ein echter
   Dreiertakt:** ein Takt hat 12 Sechzehntel (`SongSheet#bar_steps`), also
   12er-Muster im Arrangement, 12 Zeichen je Tab-Takt, eigene Grooves
   (`DrumGroove::IN_THREE`, Standard `waltz`), drei Einzähler-Klicks. Zwei
   Akkorde in einem 3/4-Takt teilen sich 2 + 1 Schläge. Wechselt ein Song die
   Taktlänge, fängt die Band bei den Standardmustern neu an (Energie, Gitarre
   und Klänge bleiben), alte Tabs müssen von Hand umgeschrieben werden.
   2/4 bestimmt weiterhin nur die Akkorddauer; die Muster laufen in
   16er-Zyklen weiter. 6/8 gibt es nicht — als 3/4 notieren.
9. **Griffbilder** (`ChordShape`, `ChordDiagramsHelper#chord_diagram`): auf
   der Songseite eine Leiste „Griffe“ (jeder Akkord einmal, `Song#chord_shapes`),
   beim Spielen groß neben dem Akkord in „Jetzt“. Gängige offene Griffe aus
   `ChordShape::STOCK` (nur Standardstimmung), alles andere sucht
   `ChordShape::Search` auf dem Griffbrett: Bass auf der tiefsten klingenden
   Saite, alle Töne (Quinte bei 4+ Tönen optional), Spanne ≤ 3 Bünde,
   ≤ 4 Finger (Barré zählt als einer), Leersaiten bevorzugt. Stimmung =
   die der Riffs (`Song#tuning`). SVG in `currentColor`, also in beiden Themes.
6. **Code eingefroren:** `songs.code` wird gespielt und nur bei Änderungen
   neu gebaut (`Song#rebuild_code!`: Speichern, Arrangieren, „Code neu bauen“).
7. Jeder Code-Bau legt den Song in den **Song-Ordner** (`Setting.songs_root`,
   Einstellungen; Fallback `SONGS_ROOT`, dann `exports/`): `SongExport` schreibt
   `<ordner>/<song.folder>/live.rb` + `NOTES.md`. Ordnername bleibt ab dem
   ersten Export stabil. Nur Dateien mit Export-Markierung in Zeile 1 werden
   überschrieben, handgeschriebene nie. Git fasst die App nicht an. Löschen
   eines Songs nimmt seine markierten Dateien mit.

Oben sitzt die **Kontrollleiste** (`ControlPanel`, `controls/_panel`): Lämpchen
für Sonic Pi (aus / blinkt beim Hochfahren / an, mit Start-Knopf), Song (letzte Takt-Meldung jünger als 3 s) und KI (Job läuft).
Ein Turbo-Frame, der sich per `poll`-Controller alle 2 s neu holt.

Darunter, sobald ein Song gestartet wurde, die **Transportleiste** als eigener
Streifen (`.transport-bar`, Frame `transport`): Spielen,
Stopp, Nochmal, Weiter, Schluss, Endlos für `NowPlaying.started_song_id` —
bleibt nach Stopp stehen, auf jeder Seite. Knöpfe antworten im Frame; Spielen/
Stopp leiten bei `Turbo-Frame: transport` auf `transport_path` um, denn Frame-
Requests bekommen kein Layout und die Leiste wäre sonst leer.

Unter den Leisten **immer drei Bereiche** (`layouts/application`): links
`_sidebar_left` (Reiter Songs = Repertoire, Text = Songtext), Mitte die Seite,
rechts `_sidebar_right` mit dem **Claude-Chat** (`SongChat`, `SongChatJob`,
`song_messages`). Beide Seiten fahren ein (Schiene mit Griff, `sidebars`-
Controller); Zustand und Reiter liegen in Cookies (`sidebar_left`,
`sidebar_right`, `sidebar_tab`), damit der Server gleich richtig zeichnet.
Worum es geht, sagt `sidebar_song`: der Song der Seite, sonst der zuletzt
gestartete. Das Chat-Formular ist `data-turbo-permanent` mit Song-Id in der
`id` und wird per JS geleert, nicht per Stream ersetzt.

**Claude ändert Songs direkt** (Chat rechts). Schichten, damit der Wechsel auf
RubyLLM nur einen Adapter kostet:
- `SongTools::*` (`get_song`, `edit_sheet`, `edit_band`, `edit_riffs`,
  `rearrange`, `play`, `stop`) — reines Ruby (Name, Beschreibung, JSON-Schema,
  `call(song, args)`), kennt weder MCP noch RubyLLM. `edit_sheet`/`edit_riffs`
  gehen über `ThroughEditor` durch `SongEditor`, also dieselben Prüfungen wie
  im Editor. `rearrange` startet `ArrangeSongJob(summary:)`: Ergebnis kommt
  als Änderung mit Rückgängig, Fehlschlag als Chat-Nachricht. `play`/`stop`
  ändern nichts am Song und sind nicht rückgängig zu machen.
- `SongChange.record(song, summary) { … }` — Schnappschuss vorher, Code neu
  bauen, `LiveSwap` (gemeinsam mit dem Editor). `undo!` nimmt die Änderung
  und alle danach zurück. Assoziation heißt `changes_made` (`changes` ist AR).
- `SongChat` → `client.call(prompt, toolbox:)`. Zwei Clients, `Ai.chat`
  wählt: `SongTools::ClaudeCliClient` (`claude -p --mcp-config …
  --strict-mcp-config --allowedTools mcp__robostage__*`, Subscription) und
  `SongTools::RubyLlmClient`, der je Tool ein `RubyLLM::Tool` baut und
  `toolbox.run` im selben Prozess ruft (kein MCP nötig).
- **Streaming:** `client.call(prompt, toolbox:, on_tool:) { |text| … }` — Block
  für Textstücke, `on_tool` für Werkzeug-Namen (wie RubyLLMs Block und
  `on_tool_call`). `ClaudeCli` nutzt dafür `stream-json --include-partial-
  messages`; `ChatDraft` zeigt den wachsenden Entwurf (`draft_<job_id>`) und
  die `activity` des Werkzeugs. Die meiste Wartezeit ist Start + Werkzeuge,
  nicht Schreiben.
- MCP-Endpunkt `POST /songs/:id/mcp` (`McpController`, `SongTools::Mcp`,
  handgeschriebenes JSON-RPC) **muss in Puma laufen**: `NowPlaying` und der
  `async`-Cable-Adapter leben nur im Server-Prozess. Token in `tmp/mcp_token`
  (geteilt von Server, Jobs, Konsole), URL aus `PORT` bzw. `APP_URL`.

`examples/starlight/` ist die handgeschriebene Vorlage, nach der `Groove`
gebaut wurde (4-Takt-Sektionen, `get[:section]`, `:clock` zuletzt definieren).
Kam am 2026-10-20 aus mcblinded herüber, weil es ein Muse-Cover ist.

**Zwei Wege zur KI** (`Ai`, `config/initializers/ai.rb`): ohne
`ANTHROPIC_API_KEY` das lokale `claude -p` (`ClaudeCli`, Robins Subscription),
mit Key die Anthropic-API über RubyLLM (`ClaudeApi`, Modell aus `AI_MODEL`,
Standard `claude-opus-5-5`, immer gestreamt, Key per `RubyLLM.context` statt
global). Beide scheitern mit `Ai::Failed`. `bin/dev` (foreman) liest `.env`:
**steht der Key dort, fragt auch der Laptop die API und nicht mehr die
Subscription.** Specs sprechen nie mit der API (WebMock,
`spec/support/claude_api_answers.rb`). **Offline-fähig bleiben:** alles
schon Erzeugte spielt ohne Netz.

## Design

**Flach und eckig** (seit 2026-11-22, vorher ein Oldschool-Amp mit Tolex,
Chrom und Pilotlampen, der zu rundlich und zu 3D war): keine Rundungen, keine
Verläufe, keine Schatten; 2-px-Linien und volle Farbflächen. Vorbild White
Stripes, ein Schuss Lego. Muss funktional bleiben und darf nicht trashig wirken.

- **Weiß, Schwarz, ein Rot.** Rot heißt immer „jetzt“ oder „los“: Akkordanzeige,
  Wunschfeld (`.grille`), Spielen, der laufende Akkord und Teil.
- **Steine:** Jeder Songteil hat eine feste Farbe (`brick_class`, `.brick-1…4`,
  `.brick-0` = Tinte), im Ablauf, über seinem Akkordblock (`.part-tag`) und im
  Editor (`form_order#paint`). Gelb (`--latched`) = eingerastet (Endlos).
- **Leiste oben:** weiß mit Linie, „robostage“ als roter Block in der Ecke.
  Lämpchen (`.lamp`) sind gefüllte Quadrate, grau = aus, rot = an, damit sie
  nicht wie Checkboxen aussehen.
- **Der linke Bereich scrollt nicht, er blättert** (`pages`-Controller,
  `layouts/_pager`): Songs und Songtext werden auf Seiten verteilt, die in die
  Höhe passen; der Text bricht nur an Leerzeilen.
- Die Klassen heißen noch nach dem Amp (`grille`, `footswitch`, `lamp`, `silk`).
- **Schrift: DIN Condensed** (Titel, Akkorde) + **DIN Alternate** (Text),
  Systemschriften, weil offline. Geräte ohne DIN (Windows, Android) bekommen
  **Barlow** aus `app/assets/fonts/` (OFL, liegt bei), nie aus dem Netz.
- **Tonarten und Akkorde nie in Versalien**: aus „Gm" wird sonst „GM", Moll
  wird Dur. Kleine Beschriftungen stehen deshalb ohne `uppercase`.

## Starten

```bash
tail -f /dev/null | SONGS_ROOT=../blackminded/songs PORT=4567 bin/dev
```

- Port 3000 ist oft von Robins trendence-Puma belegt → **4567**.
- Ohne offenes stdin beendet sich `tailwindcss:watch`, foreman reißt alles mit.
- Tailwind wird nur über `bin/dev` neu gebaut, nicht über `rails server`.
- Alter Puma hält den Port; `pkill -f "rails server"` trifft ihn nicht.

## Sonic Pi

Sonic Pi 5.0 (`brew install --cask sonic-pi`), die App muss laufen. Der Client
steckt in `lib/sonic_pi.rb` + `lib/osc.rb` (kopiert aus `mcblinded/bin/play`).
`bin/play` nutzt ihn ohne Rails: `bin/play <datei>`, `-e <code>`, `--stop`,
`--status`, `--record <datei> -o <wav> -t <s>`.

- **Nicht auf das Gem `spx` umstellen** — gegen 4.5 geschrieben. Port und Token
  stehen in Sonic Pi 5 in den Prozessargumenten des Spider-Servers (`ARGV[1]`,
  `ARGV[6]`) und ändern sich bei jedem Neustart. Senden an `127.0.0.1`, nicht
  `localhost` (löst auf macOS zuerst nach `::1` auf, Pakete verschwinden lautlos).
- **Sonic Pi aus der App starten nur ohne unsere Ruby-Umgebung.** `open -a`
  reicht das Environment weiter, und Sonic Pis eigenes Ruby stirbt beim Boot
  an `RUBYOPT=-rbundler/setup`/`GEM_HOME`/`BUNDLE_GEMFILE` — die GUI meldet dann
  „Error reading ports via Boot Daemon", `daemon.log` bleibt leer.
  `SonicPiApp.launch` räumt `RUBY*`/`BUNDLE*`/`GEM_*` vorher ab.
- **Code > 8 KB über `run_file`**, nicht per UDP (macOS-Limit 9216 B).
- **Eingebaute Funktionsnamen dürfen keine Variablennamen sein** (`ring`,
  `spread`, `line`, `range`, `knit`, `scale`, `chord`, `tick` …) — sonst
  verwirft Sonic Pi den ganzen Puffer mit `PreParseError`. `CodeCheck` prüft das.
- **Erfolgreiche Läufe werden nicht protokolliert**, Fehler nur in
  `~/.sonic-pi/log/spider.log`. Objektiv prüfen per Aufnahme (WAV ist 24 Bit).
- **Überlast:** zu viele Synths pro Sechzehntel lassen Sonic Pi nach Sekunden
  verstummen. Ein `:dsaw` pro Note, keine Dopplung.
- **Kein Ton, aber Akkorde laufen mit** = Sonic Pi spielt aufs falsche Gerät.
  Sonic Pi → Einstellungen → Audio → Gerät fest wählen.
  Diagnose in `~/.sonic-pi/log/supersonic.log`.

## Auf einem Server (Container)

Auf einem Server gibt es keine Sonic-Pi-App. `Dockerfile` packt App und Sonic
Pi in **einen** Container (gemeinsames Loopback: OSC hin, Takt-Meldungen
zurück), `bin/docker-entrypoint` startet vor dem Server den Wächter.

- **`bin/sonic-pi-headless`** (`lib/sonic_pi_headless.rb`, nur stdlib) ersetzt
  Sonic Pis eigenen Daemon: startet `jackd` (Dummy-Treiber) → SuperSonic
  (`--audio-driver JACK`) → Spider auf festen Ports, mit `STREAM_HOSTS` dazu
  mediamtx und GStreamer (JACK → Opus → RTSP → WebRTC/WHEP). Stirbt eines,
  startet die ganze Kette neu. Zustand in `SONIC_PI_STATUS` (JSON).
- **Mit `SONIC_PI_STATUS` gesetzt** liest `SonicPi.running` die Zustandsdatei
  statt der Prozessliste (Token aus `SONIC_PI_TOKEN`), `SonicPiApp.state`
  zeigt booting/restarting als „startet“, `launch` tut nichts.
- **Login** (Devise, `User`, `SessionsController`): `config.x.login`, in
  Production an, sonst aus (`LOGIN=1`/`LOGIN=0`). Ein Konto, keine
  Registrierung, kein Passwort-Reset per Mail: `bin/rails login:set` legt es
  an oder setzt ein neues Passwort (`User.keep`). Rate-Limit nach Adresse,
  nicht nach Konto. `CONTACT` (E-Mail) setzt unter das Formular einen
  Hinweis, wohin sich Interessierte wenden. Auch die Cable-Verbindung fragt dann nach dem Nutzer;
  `/up` und der MCP-Endpunkt (eigenes Token) bleiben frei.
- **Landing-Page** (`WelcomeController`, Layout `welcome`, `Showcase`):
  Ist der Login an, sieht ein Fremder unter `/` die Seite statt des Logins
  (Routen-Constraint über Warden); wer angemeldet ist, und jeder auf dem
  Laptop, landet im Repertoire. Eine eigene Adresse hat die Seite nicht;
  lokal ansehen mit `LOGIN=1`. Oben spielt
  der `demo`-Controller einen erfundenen Song stumm durch (`Showcase::SHEET`,
  niemandes Song): die Akkorde des Teils in einer Reihe, der klingende als
  weißes Feld. Der Controller erbt bewusst nicht von `ApplicationController`
  (kein Login, keine Browser-Sperre). Die Screenshots der Seite sind die des
  README (`app/assets/images/stage-*.jpg`).
- **Ton im Browser:** Knopf „Ton“ in der Kontrollleiste (`stream`-Controller,
  WHEP), nur wenn `config.x.stream` gesetzt ist (`STREAM_URL` oder
  `STREAM_HOSTS`). Mit `STREAM_HOSTS` geht das Angebot des Browsers durch die
  App (`POST /stream`, `StreamsController`, `Whep`) an mediamtx auf Loopback:
  der Ton liegt hinter Login und Zertifikat der App, nach außen muss nur
  8189/TCP (ICE). `#stream` ist `data-turbo-permanent`, die Verbindung
  überlebt Seitenwechsel; bricht sie ab, holt er sie neu.
- **Production ist ein Prozess**, wie Development: Jobs `:async`, Cable
  `async`, eine SQLite-Datei. Die Solid-Gems sind deshalb raus.
  `DISABLE_SSL=1` für einen Versuch über HTTP.
- Fallen: `docker run --shm-size=1g` (JACK und Engine reden über Shared
  Memory); `LD_LIBRARY_PATH` des AppImages nur für Sonic Pis eigene Prozesse;
  `/dev/shm/jack*` und `SuperSonic_*` vor jedem Start löschen; Browser
  verwerfen ICE-Kandidaten auf `127.0.0.1`, `STREAM_HOSTS` muss eine Adresse
  sein, die der Browser wirklich erreicht; Server nur über `bin/rails server`
  starten (sonst kein `StepListener`).
- **Kamal:** `config/deploy.example.yml` + `.kamal/secrets.example` sind die
  Vorlage; die echten `config/deploy.yml` und `.kamal/secrets` sind
  gitignored (Repo ist öffentlich: keine Server-Adresse, keine Secrets, auch
  nicht hier). Registry `localhost:5555` (kein Konto), Build `amd64`.
  `.kamal/hooks/pre-app-boot` stoppt den alten Container vor dem neuen, weil
  8189, Sonic Pi und die SQLite-Datei nur einem gehören können.
  `SONGS_ROOT=/rails/storage/songs`, sonst ist der Song-Ordner im Container
  nicht beschreibbar.
- **KI im Container:** nur über die API, Secret `ANTHROPIC_API_KEY` in
  `.kamal/secrets` und `config/deploy.yml`; ohne Key bleiben Wunsch,
  Arrangieren und Chat stumm.
- **Noch offen:** Latenzausgleich zwischen Lead-Sheet und Stream.

## Fallen in der App

- `data-turbo-permanent` **nie** auf `#now_playing` selbst (Turbo ignoriert dann
  Stream-Replaces) — es sitzt auf der Hülle `#now_playing_frame`.
- `config.x.<unset>` liefert ein leeres `OrderedOptions`, nicht `nil`.
- Headless Chrome trennt den WebSocket sofort; Mitlaufen nur per CDP-Skript prüfbar.

## Konventionen

- **Sprache:** Kommunikation auf Deutsch, Code und Commits auf Englisch
- **Commits:** ohne jede AI-Referenz — kein `Co-Authored-By`, kein „Generated
  with", keine Werkzeugnennung.
- **Stil:** StandardRB (`bundle exec standardrb`)
- **TDD:** RSpec, Failing Test zuerst. Kein Testzwang für Klang.
- **Musikalische Urteile trifft Robin.**
