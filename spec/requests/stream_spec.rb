require "rails_helper"

RSpec.describe "The sound in the browser", type: :request do
  it "is not offered where Sonic Pi sounds on the machine itself" do
    get root_path
    expect(response.body).not_to include('data-controller="stream"')
  end

  context "on a server that streams what Sonic Pi plays" do
    before { allow(Rails.configuration.x).to receive(:stream).and_return(stream) }

    context "at an address of its own" do
      let(:stream) { "https://stage.example/stage/whep" }

      it "puts a switch for the sound into the bar, pointing at the stream" do
        get root_path
        expect(response.body).to include('data-controller="stream"', 'data-stream-url-value="https://stage.example/stage/whep"')
      end

      # The connection must outlive the pages: a visit to another song may
      # not cut the music.
      it "keeps the switch across page visits" do
        get root_path
        expect(response.body).to match(/id="stream"[^>]*data-turbo-permanent/)
      end
    end

    context "on the host of the app" do
      let(:stream) { :same_host }

      # Through the app, so the sound is behind the same login and the same
      # certificate as the page.
      it "points at the app itself" do
        get root_path
        expect(response.body).to include('data-stream-url-value="/stream"')
      end

      it "hands the browser's offer to the stream server and its answer back" do
        allow(Whep).to receive(:answer).with("v=0 offer").and_return("v=0 answer")
        post stream_path, params: "v=0 offer", headers: {"Content-Type" => "application/sdp"}
        expect(response).to have_http_status(:created)
        expect(response.media_type).to eq("application/sdp")
        expect(response.body).to eq("v=0 answer")
      end

      it "says so when the stream server is not there, so the browser tries again" do
        allow(Whep).to receive(:answer).and_raise(Whep::Unavailable)
        post stream_path, params: "v=0 offer", headers: {"Content-Type" => "application/sdp"}
        expect(response).to have_http_status(:service_unavailable)
      end

      it "is behind the login like everything else" do
        Rails.configuration.x.login = true
        allow(Whep).to receive(:answer)
        post stream_path, params: "v=0 offer", headers: {"Content-Type" => "application/sdp"}
        expect(response).to redirect_to(new_user_session_path)
        expect(Whep).not_to have_received(:answer)
      ensure
        Rails.configuration.x.login = false
      end
    end
  end

  it "has no stream to hand out where nothing is streamed" do
    post stream_path, params: "v=0 offer", headers: {"Content-Type" => "application/sdp"}
    expect(response).to have_http_status(:not_found)
  end
end
