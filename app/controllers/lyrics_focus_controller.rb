# The "Nur Text" switch on a song's page: latches the view that puts the
# whole text in the middle. Kept with the song, since it is the song that
# asks for it: one whose chords are known by heart and whose words are not.
class LyricsFocusController < ApplicationController
  def update
    song = Song.find(params[:song_id])
    song.update!(lyrics_focus: params[:on] == "1")
    redirect_to song_path(song), status: :see_other
  end
end
