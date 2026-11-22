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

      it "points at the stream's port on the host the page came from" do
        host! "stage.test"
        get root_path
        expect(response.body).to include('data-stream-url-value="http://stage.test:8889/stage/whep"')
      end
    end
  end
end
