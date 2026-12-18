require "rails_helper"

RSpec.describe "Only the lyrics", type: :request do
  let(:lyrics) { "Far away\nThis ship is taking me\n\nB      C#m\nHold you in my arms" }
  let(:song) { create(:song, :ready, lyrics: lyrics) }

  describe "PATCH /songs/:id/lyrics_focus" do
    it "latches the view on for the song and comes back to its page" do
      patch song_lyrics_focus_path(song), params: {on: "1"}
      expect(song.reload.lyrics_focus).to be(true)
      expect(response).to redirect_to(song_path(song))
    end

    it "latches it off again" do
      song.update!(lyrics_focus: true)
      patch song_lyrics_focus_path(song), params: {on: "0"}
      expect(song.reload.lyrics_focus).to be(false)
    end
  end

  describe "the song's page" do
    it "offers the switch, with its key, when the song has lyrics" do
      get song_path(song)
      expect(response.body).to include(song_lyrics_focus_path(song, on: "1"), 'data-hotkey="t"')
      expect(response.body[/<div id="keys".*?<\/div>/m]).to match(/<kbd[^>]*>T<\/kbd>.*?Nur Text/m)
      expect(response.body).not_to include('id="lyrics_focus"')
    end

    it "has no switch for a song without lyrics" do
      song.update!(lyrics: nil)
      get song_path(song)
      expect(response.body).not_to include("lyrics_focus")
    end

    context "with the view latched on" do
      before { song.update!(lyrics_focus: true) }

      it "puts the whole text in the middle, every stanza at once, fitted to the screen" do
        get song_path(song)
        focus = response.body[/<div id="lyrics_focus".*?<\/div>/m]
        expect(focus).to include('data-controller="fit"', "Far away\nThis ship is taking me", "Hold you in my arms")
        expect(focus.scan("data-fit-target=\"item\"").size).to eq(2)
      end

      it "leaves the chords written over the words out" do
        get song_path(song)
        expect(response.body[/<div id="lyrics_focus".*?<\/div>/m]).not_to include("C#m")
      end

      it "has the switch latched, to get back" do
        get song_path(song)
        expect(response.body).to include(song_lyrics_focus_path(song, on: "0"), 'aria-pressed="true"')
      end

      it "shows what plays in a strip, without lines of the lyrics" do
        html = ApplicationController.render(partial: "songs/now", locals: {now: NowPlaying.new(song, 1)})
        expect(html).to include("C#m", "now-strip")
        expect(html).not_to include("lyric-line")
      end

      it "keeps a strip of its own, so the big panel does not come along from the other view" do
        get song_path(song)
        expect(response.body).to include('id="now_strip_frame"')
        expect(response.body).not_to include('id="now_playing_frame"')
      end
    end
  end
end
