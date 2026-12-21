<p align="center">
  <img src="app/assets/images/logo.svg" alt="robostage logo: an electric guitar whose body is a cut ruby" width="360">
</p>

<h1 align="center">robostage</h1>

<p align="center">
  <strong>Name a song. Get a band.</strong><br>
  A play-along machine for busking: someone shouts a request, robostage writes the chart,<br>
  Sonic Pi plays drums, bass and keys, and you sing and play guitar on top.<br>
  Or write your own song and let it build the band around it.
</p>

<p align="center">
  <img src="app/assets/images/stage-light.jpg" alt="A song playing in robostage: the repertoire on the left, the current chord big on a red block with how to finger it, the transport buttons and the form as coloured keys below, the chat with Claude on the right" width="820">
</p>

---

## Why

Busking means taking requests you never rehearsed. robostage turns
*"Do you know Seven Nation Army?"* into a backing band within seconds:
the chart comes from an AI, the music comes from [Sonic Pi](https://sonic-pi.net),
and the lead sheet follows along chord by chord, so your hands can stay on the
guitar.

The AI writes **form and chords only**, never lyrics or melody. Those are
yours: paste your words into a song and they sit beside the chart while you
play.

## What it does

- **Wish in, groove out.** Type a song and an artist. A few seconds later a
  basic groove is playing in the right key and tempo.
- **Then the full arrangement.** In the background the AI writes a proper
  arrangement: drum style, bass, keys, guitar part, energy per section. It is
  swapped in *while the song plays*, at the next section boundary, without
  losing your place in the form.
- **Write your own.** Start a song from scratch in the editor: key, tempo,
  bar length, sections and chords. Press *Arrangieren lassen* and the AI
  builds the band around it. Any song can be arranged again, with a wish like
  "quieter, reggae in the chorus".
- **A lead sheet that follows.** Sonic Pi reports every chord change. The page
  shows the current chord big with how to finger it, the next one small, and
  marks the part of the form you are in. Every part has its own colour, in
  the form and over its chords, so you read the form at a glance. Your lyrics
  stay in view in a column on the left.
- **Steer it while you play.** Repeat the part, skip to the next, jump
  anywhere in the form, play the ending, or loop the whole form endlessly.
  Every command lands cleanly at a section boundary, and the transport bar
  keeps the transport buttons at hand on every page.
- **Fix what the AI got wrong.** Edit title, key, tempo, form, chords, and per
  section the groove, energy, swing and guitar style. Add guitar and bass
  riffs as plain ASCII tabs. Saving while the song plays updates it in place.
- **Talk it over.** A chat with Claude sits next to every song. Ask for more
  drive in the chorus or a darker key and Claude changes the song itself;
  every change can be undone.
- **Works offline.** Every song you have made plays again without a network.
  Only new requests and arrangements need the AI.
- **Take it home.** Every song lands in a songs folder of your choice as a
  standalone Sonic Pi file plus notes. Record any song to a WAV and download it.

## Your repertoire

The start page is your repertoire: a compact wish field on top, every song
below, wished for or written by hand. *+ Neuer Song* opens an empty editor.

<p align="center">
  <img src="docs/repertoire.jpg" alt="The repertoire: the wish field as a red block on top, then the list of songs with key, tempo and an edit button, own songs among the covers" width="820">
</p>

The editor is the heart of robostage. A song is a skeleton (key, tempo, bar
length, sections, chords, form) plus, optionally, an arrangement. Whether the
AI wrote the skeleton or you did makes no difference from there on.

<p align="center">
  <img src="docs/editor.jpg" alt="The editor: title, key and tempo, then the form as a row of coloured keys to drag into order, one colour per part" width="820">
</p>

Chords are written the way a chart writes them:

```
Am | % | F | C G
```

`|` separates bars, two chords in a bar share it, and an empty bar or `%`
holds the chord before it. A song's bars are **4/4** or **2/4**: in 2/4 the
chords change every two beats while the band keeps playing its patterns in
fours, so a slow song can change chords often without sounding rushed.

## The look

robostage is flat and square: white, black and one red, no rounded corners,
no shadows. Red always means *now* or *go*: the chord that sounds, the part
that plays, the button that starts. The other colours belong to the parts of
a song, one each, like bricks. The switch on the right of the top bar flips
between light and dark.

<p align="center">
  <img src="app/assets/images/stage-dark.jpg" alt="The same song playing, in the dark theme" width="820">
</p>

## The control bar

Across the top sit three lamps, small squares that turn red:

| Lamp | Lit | Blinking |
|------|-----|----------|
| **Sonic Pi** | the Sonic Pi server is up | Sonic Pi is starting. When it is off, a *Starten* button opens it |
| **Song** | Sonic Pi is reporting chords, with the song title next to it | — |
| **KI** | the AI is writing a chart or an arrangement | — |

Once a song has been started, a second bar appears below: the **transport
bar** with *Spielen*, *Stopp*, *Nochmal*, *Weiter*, *Schluss* and *Endlos* for
that song. It stays on every page, also after the song stopped, so you can
look at another song or edit one while the band keeps playing, and start it
again from anywhere. *Endlos* latches and turns yellow: while it is on, the
form starts again from the top instead of ending.

The left sidebar holds the repertoire and the lyrics of the song in front. It
does not scroll: both are dealt out over pages that fit its height.

## How it works

```mermaid
flowchart LR
  wish["Wish<br/><i>Starlight by Muse</i>"] --> sheet["SheetWriter<br/>Claude"]
  sheet -->|key, tempo, form, chords| groove["Groove<br/>Sonic Pi code"]
  groove --> sonic["Sonic Pi"]
  sheet --> arrange["ArrangementWriter<br/>Claude"]
  arrange -->|JSON arrangement| voices["new voices"]
  voices -->|swapped in at the<br/>next section| sonic
  sonic -->|OSC: chord step| listener["StepListener"]
  listener -->|Turbo Stream| page["Lead sheet<br/>in the browser"]
```

1. **`SheetWriter`** asks the AI for a lead sheet: title, artist, key, tempo,
   form and chords per section.
2. **`Groove`** turns it into Sonic Pi code: a `:conductor` live loop walks
   through the form and cues each section, the voices `sync` to it. The code is
   checked (`CodeCheck`) before it is sent.
3. **`ArrangeSongJob`** asks for the full arrangement as JSON, not as code:
   sounds from a fixed list, patterns a bar long (16 steps, 12 in 3/4), drum
   grooves (`rock`, `halftime`, `shuffle`, `funk`, `four_floor`, `punk`,
   `ballad`; in 3/4 `waltz`, `ballad`, `rock`, `shuffle`),
   guitar styles and energy 1–3 per part. robostage writes the code itself, so
   the AI cannot break the music.
4. Sonic Pi sends every chord step over OSC to UDP port 4570. **`StepListener`**
   runs inside the Rails server and pushes it to the page via Turbo Streams.
5. Commands are written into Sonic Pi's time state. The conductor reads them at
   the next section boundary.

### Bring your own LLM

There are two ways to the AI, and the app picks by itself:

- **No key:** the local `claude` CLI (`claude -p`), on your own Claude
  subscription. Nothing to set up beyond being logged in.
- **With `ANTHROPIC_API_KEY` set:** Claude over the Anthropic API, through
  [RubyLLM](https://rubyllm.com). This is the way for a stage on a server, and
  for a laptop without Claude Code: put the key into a `.env` beside the app
  (it is not in the repo), `bin/dev` reads it. `AI_MODEL` names the model,
  `claude-opus-5-5` by default.

Both are small: the writers need an object that answers `#call(prompt)` with
text (`ClaudeCli`, `ClaudeApi`), the chat one that also takes the song tools
(`SongTools::ClaudeCliClient`, `SongTools::RubyLlmClient`). `Ai` hands out the
right pair. `ClaudeApi` asks Anthropic; since it goes through RubyLLM, another
provider (OpenAI, Gemini, a local model via Ollama) is a change in that one
class.

## Requirements

- macOS (Sonic Pi is started with `open -a`, fonts are macOS system fonts), or Docker (see [On a server, in a container](#on-a-server-in-a-container))
- Ruby 4.0.10 and SQLite
- [Sonic Pi 5](https://sonic-pi.net): `brew install --cask sonic-pi`
- [Claude Code](https://claude.com/claude-code), logged in, for `claude -p`, or a key for the Anthropic API (see [Bring your own LLM](#bring-your-own-llm))

## Getting started

```bash
git clone git@github.com:rstammer/robostage.git
cd robostage
bin/setup --skip-server
tail -f /dev/null | PORT=4567 bin/dev
```

Open <http://localhost:4567> and press **Starten** in the control bar if Sonic Pi
is not running yet.

> `tail -f /dev/null` keeps stdin open. Without it `tailwindcss:watch` exits and
> foreman takes the whole server down with it.

## On a server, in a container

robostage also runs where there is no Sonic Pi app and no loudspeaker. The
`Dockerfile` puts the app and Sonic Pi into one container:
`bin/sonic-pi-headless` keeps Sonic Pi running without its GUI, on a sound
card in software, and streams what it plays to the browser over WebRTC. A
*Ton* switch in the top bar turns the sound on.

```bash
docker build -t robostage .
docker run --rm --name robostage --shm-size=1g -p 3000:3000 -p 8189:8189 \
  -e SECRET_KEY_BASE=$(openssl rand -hex 64) -e DISABLE_SSL=1 \
  -e STREAM_HOSTS=192.168.0.10 \
  -v robostage_storage:/rails/storage robostage
docker exec -it robostage bin/rails login:set
```

`STREAM_HOSTS` is an address your browser reaches the machine at; `127.0.0.1`
will not do, browsers drop it. The sound itself comes over port 8189; the
browser asks for it through the app.

A stage on a server stands in the open, so there it asks for a **login**.
There is one account and nobody can sign up: `bin/rails login:set` opens it,
and sets a new password when the old one is forgotten. On a laptop the app
asks for nothing; `LOGIN=1` or `LOGIN=0` says otherwise.

To keep it on a server of your own, [Kamal](https://kamal-deploy.org) does
the rest: `config/deploy.example.yml` and `.kamal/secrets.example` show how,
with a certificate from the proxy and no registry account. Your own
`config/deploy.yml` and `.kamal/secrets` stay out of the repo. A deploy stops
the running container before it starts the new one (`.kamal/hooks/pre-app-boot`),
because the sound's port, Sonic Pi and the database belong to one container
at a time; the stage is dark for a few seconds.

The AI on a server needs a key for the Anthropic API, as the secret
`ANTHROPIC_API_KEY` (see [Bring your own LLM](#bring-your-own-llm)): there is
no Claude Code in the container. Without the key the stage plays and edits,
but wishes, arrangements and the chat stay unanswered.

## Keyboard

The song's page listens to the keyboard, so you never have to let go of the
guitar for long.

| Key | Action |
|-----|--------|
| <kbd>P</kbd> | play |
| <kbd>S</kbd> / <kbd>Esc</kbd> | stop |
| <kbd>R</kbd> | repeat the current part |
| <kbd>N</kbd> / <kbd>→</kbd> | next part |
| <kbd>E</kbd> | play the ending |
| <kbd>L</kbd> | loop the form on or off |
| <kbd>1</kbd>–<kbd>9</kbd> | jump to that part of the form |

### MIDI foot controller (planned)

The transport buttons on the page are meant to become real footswitches: a MIDI foot
controller sending the same commands, so both hands stay on the guitar. This is
planned but **not built or tried yet**. A pedal that sends plain keystrokes
should already work with the keys above, since the page only listens for
keys, but that has not been tried either.

## Riffs as tabs

In the editor every section can carry a guitar riff, a bass riff, or both.
Tick *Gitarre* or *Bass* and the box fills with the strings and an empty bar,
ready for frets, written the way guitarists write them anyway:

```
e|----------------|----------------|
B|----------------|----------------|
G|----------------|----------------|
D|----------------|----------------|
A|--7--7-10-7-5-3-|-2--------------|
E|----------------|----------------|
```

A bass tab has four strings:

```
G|----------------|
D|----------------|
A|0-------0---3---|
E|--------------1-|
```

One character is a sixteenth, 16 per bar (12 in 3/4). `x` is a dead note, `-` lets it ring.
Tunings: standard, drop D, half a step down and D standard; the bass follows
the guitar's lowest four strings an octave down. Riffs repeat until their
section ends. Where the bass plays a riff, the arranged bass line rests.

## The songs folder

Choose a folder under **Einstellungen** in the control bar. Every song lands
there as `<folder>/<song>/live.rb` and `NOTES.md`, rewritten whenever the song
is saved, arranged or rebuilt; deleting a song takes its files away again. The
`live.rb` plays on its own, without the app. robostage never touches git:
make the folder a repository and version it yourself.

Until a folder is chosen, songs land in `SONGS_ROOT` if set, else in
`exports/` (gitignored). Each song keeps its folder name from the first time
it is written, so renaming a song does not scatter its history.

Exported files carry a mark in their first line and are overwritten next
time. Take the mark out and the file counts as hand-written: it is never
touched again.

A song keeps its Sonic Pi code: it sounds the way it did when last saved or
arranged, even after the groove engine has changed. **Code neu bauen** on the
song's page brings it up to date.

Lyrics stay in the app: they are not written to the songs folder and never
sent to the AI.

## Recording a WAV

*WAV aufnehmen* on a song's page plays it once through, with the loop off,
and records what Sonic Pi sounds. Sonic Pi cannot render faster than it
plays, so a three-minute song takes three minutes and you hear it while it
records. The take is then offered as a download, named after the song, and
kept out of git under `storage/recordings/`.

## Playing without the app

`bin/play` sends a file straight to Sonic Pi, through the same client the app
uses:

```bash
bin/play examples/starlight/live.rb
bin/play -e 'set :section, :verse'
bin/play --stop
bin/play --status
bin/play --record examples/starlight/live.rb -o take.wav -t 30
```

[`examples/starlight/`](examples/starlight) is the hand-written play-along the
generated grooves are modelled on. Next to it lie three songs exported from
robostage, each with its `live.rb` and `NOTES.md`:

- [`traveller/`](examples/traveller): an own song, written in the editor, in 2/4
- [`something_in_the_way/`](examples/something_in_the_way): Nirvana, wished for and arranged by the AI
- [`crawling/`](examples/crawling): Linkin Park, wished for and arranged by the AI

```bash
bin/play examples/crawling/live.rb
```

## Sonic Pi, the hard way

robostage talks OSC to Sonic Pi directly, with no gem in between. A few things
learned along the way:

- **Port and token change on every Sonic Pi restart.** Sonic Pi 5 no longer logs
  them. They are read from the spider server's process arguments each time.
- **Send to `127.0.0.1`, not `localhost`.** On macOS `localhost` resolves to
  `::1` first, the server only listens on IPv4, and the packets vanish
  silently.
- **macOS drops UDP datagrams over 9216 bytes.** Longer code is written to a
  file and handed over with `run_file`.
- **Sonic Pi's own Ruby dies on Bundler's environment.** When the app starts
  Sonic Pi, it clears `RUBYOPT`, `GEM_HOME` and `BUNDLE_GEMFILE` first.
- **Built-in function names cannot be variable names.** `ring`, `line`,
  `range` and friends make Sonic Pi reject the whole buffer. `CodeCheck` catches
  that before sending.

## Development

```bash
bundle exec rspec        # tests
bundle exec standardrb   # style
bin/rails zeitwerk:check
```

Specs cover everything that is plain Ruby: lead sheets, arrangements, grooves,
tabs, the editor, export, the OSC client. Sound is checked by ear, and by
recording takes with `bin/play --record`.

The screenshots show the songs of
[this repertoire](https://github.com/rstammer/songs); no lyrics are in them.

## Origin

robostage grew out of [blackminded](https://github.com/rstammer/blackminded)
(then called mcblinded), which keeps the songs of the band blackminded in
digital form, where it started as `stage/`. It now stands on its own and works
for any band, or for one person with a guitar on a street corner.

## License

[MIT](LICENSE) © 2026 Robin Stammer
