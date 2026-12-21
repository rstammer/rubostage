require "rails_helper"

# A client that follows a plain redirect repeats its request there, method
# and all: a DELETE answered with "found" at the song's page would delete the
# song. "See other" makes the next request a GET, whoever asks.
RSpec.describe "A redirect after a change", type: :request do
  let(:song) { create(:song, :ready) }

  before { allow(Player).to receive(:stop) }

  it "says 'see other' after stopping the music" do
    delete playback_path, headers: {"HTTP_REFERER" => song_url(song)}
    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(song_url(song))
  end

  it "says 'see other' after deleting a song" do
    delete song_path(song)
    expect(response).to have_http_status(:see_other)
  end

  it "says 'see other' after saving the settings" do
    patch settings_path, params: {songs_root: Setting.songs_root.to_s}
    expect(response).to have_http_status(:see_other)
  end

  it "stays a plain redirect after a look" do
    pending_song = create(:song)
    get edit_song_path(pending_song)
    expect(response).to have_http_status(:found)
  end
end
