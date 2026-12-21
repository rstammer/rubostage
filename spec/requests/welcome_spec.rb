require "rails_helper"

RSpec.describe "The front door", type: :request do
  context "on a laptop, where the stage is the player's own" do
    it "is not in the way: the start page is the repertoire" do
      get root_path
      expect(response.body).to include("Repertoire")
      expect(response.body).not_to include("Wunsch rein")
    end

    it "has no address of its own" do
      get "/willkommen"
      expect(response).to have_http_status(:not_found)
    end
  end

  context "on a server" do
    around do |example|
      Rails.configuration.x.login = true
      example.run
    ensure
      Rails.configuration.x.login = false
    end

    it "greets a stranger at the start page instead of sending them to the login" do
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Wunsch rein", "Band raus")
    end

    it "shows the way in and the way to the code" do
      get root_path
      expect(response.body).to include(%(href="#{new_user_session_path}"), "Anmelden")
      expect(response.body).to include('href="https://github.com/rstammer/robostage"')
    end

    it "gives away nothing of what is on the stage" do
      create(:song, :ready)
      get root_path
      expect(response.body).not_to include("Starlight", "Einstellungen", "Mit Claude reden")
    end

    it "plays a song without a sound: the chords of the part in a row, the first one sounding" do
      get root_path
      expect(response.body).to include('data-controller="demo"', "Strophe", "Refrain")
      page = Nokogiri::HTML(response.body)
      row = page.at_css('[data-demo-target="row"]:not([hidden])')
      expect(row.css('[data-demo-target="cell"] .door-chord').map { |chord| chord.text.strip }).to eq(%w[Am F C G])
      expect(row.css(".door-cell-now .door-chord").map { |chord| chord.text.strip }).to eq(%w[Am])
      expect(page.css('[data-demo-target="row"][hidden]').size).to eq(1)
      expect(response.body).to include('aria-label="Griff Am: x02210"')
    end

    it "says who it is made for" do
      get root_path
      expect(response.body).to include("Made for street music")
    end

    it "is there for browsers the stage itself would turn away" do
      get root_path, headers: {"User-Agent" => "Mozilla/5.0 (Windows NT 6.1; rv:52.0) Gecko/20100101 Firefox/52.0"}
      expect(response).to have_http_status(:ok)
    end

    it "still sends a stranger to the login everywhere else" do
      get new_song_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "steps aside for the player: their start page is the repertoire" do
      user = create(:user)
      post user_session_path, params: {user: {email: user.email, password: user.password}}
      get root_path
      expect(response.body).to include("Repertoire")
      expect(response.body).not_to include("Wunsch rein")
    end
  end
end
