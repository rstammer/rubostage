class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # On a server the stage stands in the open, and only the player may on it.
  before_action :authenticate_user!, if: -> { Rails.configuration.x.login }

  helper_method :sidebar_song, :sidebar_state, :sidebar_tab

  # After a change the answer is "see other", so whoever follows it asks
  # with a GET. A plain redirect lets a client repeat its DELETE at the
  # place it is sent to.
  def redirect_to(options = {}, response_options = {})
    response_options = {status: :see_other}.merge(response_options) unless request.get? || request.head?
    super
  end

  private

  def after_sign_out_path_for(_scope) = new_user_session_path

  # The song the sidebars are about: the one on the page, or else the one
  # last started, which the transport bar keeps at hand too.
  def sidebar_song
    return @sidebar_song if defined?(@sidebar_song)

    page = @song if @song&.persisted?
    page ||= Song.find_by(id: NowPlaying.started_song_id) if NowPlaying.started_song_id
    @sidebar_song = page if page&.ready?
  end

  # Drawn in or out, as the player left it. Kept in a cookie rather than in
  # the browser alone, so the page is drawn that way from the start.
  def sidebar_state(side)
    (cookies[:"sidebar_#{side}"] == "closed") ? "closed" : "open"
  end

  def sidebar_tab
    (cookies[:sidebar_tab] == "text") ? "text" : "songs"
  end
end
