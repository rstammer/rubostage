require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "connects anyone on a laptop" do
    expect { connect "/cable" }.not_to raise_error
  end

  context "on a server" do
    around do |example|
      before = Rails.configuration.x.login
      Rails.configuration.x.login = true
      example.run
    ensure
      Rails.configuration.x.login = before
    end

    it "turns a stranger away" do
      expect { connect "/cable", env: {"warden" => instance_double(Warden::Proxy, user: nil)} }
        .to have_rejected_connection
    end

    it "connects the player" do
      user = create(:user)
      connect "/cable", env: {"warden" => instance_double(Warden::Proxy, user: user)}
      expect(connection.current_user).to eq(user)
    end
  end
end
