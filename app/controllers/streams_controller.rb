# The sound of a stage on a server: takes the browser's offer to the stream
# server beside the app and returns its answer. See Whep.
class StreamsController < ApplicationController
  rescue_from(Whep::Unavailable) { head :service_unavailable }

  def create
    return head :not_found unless Rails.configuration.x.stream == :same_host

    render plain: Whep.answer(request.raw_post), status: :created, content_type: "application/sdp"
  end
end
