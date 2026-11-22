require "rails_helper"

RSpec.describe "The keys under the bars", type: :request do
  let(:song) { create(:song, :ready) }

  it "stand on a song's page, where they work, each with what it does" do
    get song_path(song)
    strip = response.body[/<div id="keys".*?<\/div>/m]
    expect(strip).to be_present
    {"P" => "Spielen", "S" => "Stopp", "R" => "Nochmal", "N" => "Weiter", "E" => "Schluss", "L" => "Endlos", "1–9" => "Springen"}.each do |key, action|
      expect(strip).to match(/<kbd[^>]*>#{key}<\/kbd>.*?#{action}/m)
    end
  end

  it "sit in the header, so they stay in view" do
    get song_path(song)
    expect(response.body[/<header.*?<\/header>/m]).to include('id="keys"')
  end

  it "are not shown where no key does anything" do
    get root_path
    expect(response.body).not_to include('id="keys"')
  end

  it "are not shown for a song that is still being written" do
    get song_path(create(:song))
    expect(response.body).not_to include('id="keys"')
  end
end
