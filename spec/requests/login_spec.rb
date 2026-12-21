require "rails_helper"

RSpec.describe "The login", type: :request do
  let(:user) { create(:user) }

  before { SessionsController::ATTEMPTS.clear }

  def log_in(password: user.password)
    post user_session_path, params: {user: {email: user.email, password: password}}
  end

  context "on a laptop, where the stage is the player's own" do
    it "asks for nothing" do
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Abmelden")
    end
  end

  context "on a server" do
    around do |example|
      before = Rails.configuration.x.login
      Rails.configuration.x.login = true
      example.run
    ensure
      Rails.configuration.x.login = before
    end

    it "sends a stranger to the login, whatever the page of the stage" do
      [songs_path, new_song_path, settings_path, controls_path, transport_path].each do |path|
        get path
        expect(response).to redirect_to(new_user_session_path), path
      end
    end

    it "lets a stranger change nothing" do
      song = create(:song, :ready)
      delete song_path(song)
      expect(response).to redirect_to(new_user_session_path)
      expect(Song.exists?(song.id)).to be(true)
    end

    it "shows a login that carries none of the stage" do
      create(:song, :ready)
      get new_user_session_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Anmelden", 'type="password"')
      expect(response.body).not_to include("Starlight", "Einstellungen", "Mit Claude reden")
    end

    it "says nothing about who to write to when the server names nobody" do
      get new_user_session_path
      expect(response.body).not_to include("mailto:")
    end

    context "when the server names someone to write to" do
      around do |example|
        Rails.configuration.x.contact = "someone@example.com"
        example.run
      ensure
        Rails.configuration.x.contact = nil
      end

      it "tells a stranger at the login where to ask" do
        get new_user_session_path
        expect(response.body).to include("Interesse", 'href="mailto:someone@example.com"')
      end
    end

    it "lets the player in with the right password" do
      log_in
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Repertoire", "Abmelden")
    end

    it "keeps everyone else out and says why" do
      log_in(password: "not the password")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("E-Mail oder Passwort stimmt nicht")
      get settings_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "locks the stage again on the way out" do
      log_in
      delete destroy_user_session_path
      expect(response).to redirect_to(new_user_session_path)
      get settings_path
      expect(response).to redirect_to(new_user_session_path)
      get root_path
      expect(response.body).to include('data-controller="demo"')
    end

    it "opens no account to whoever asks for one" do
      get "/users/sign_up"
      expect(response).to have_http_status(:not_found)
      get "/users/password/new"
      expect(response).to have_http_status(:not_found)
    end

    it "slows down whoever guesses passwords" do
      11.times { log_in(password: "not the password") }
      expect(response).to have_http_status(:too_many_requests)
    end

    it "still answers the health check" do
      get rails_health_check_path
      expect(response).to have_http_status(:ok)
    end

    it "leaves the song tools to their own token" do
      song = create(:song, :ready)
      post song_mcp_path(song), params: {jsonrpc: "2.0", id: 1, method: "initialize"}.to_json,
        headers: {"Authorization" => "Bearer #{Rails.application.config.x.mcp_token}", "Content-Type" => "application/json"}
      expect(response).to have_http_status(:ok)
    end
  end
end
