require "net/http"

# The stream server's door for browsers (WHEP): an offer goes in, an answer
# comes out, and the sound then flows past the app. The stream server listens
# on this machine only; the app stands in front of it, so the sound sits
# behind the app's login and its certificate.
module Whep
  class Unavailable < StandardError; end

  module_function

  def answer(offer, port: SonicPiHeadless::PORTS[:whep])
    uri = URI("http://127.0.0.1:#{port}/#{SonicPiHeadless::STREAM_PATH}/whep")
    response = Net::HTTP.start(uri.host, uri.port, open_timeout: 2, read_timeout: 5) do |http|
      http.post(uri.path, offer, "Content-Type" => "application/sdp")
    end
    raise Unavailable, "stream server answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    response.body
  rescue SystemCallError, Net::OpenTimeout, Net::ReadTimeout, EOFError => e
    raise Unavailable, e.message
  end
end
