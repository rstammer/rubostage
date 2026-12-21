require "rails_helper"

RSpec.describe User do
  describe ".keep" do
    it "opens the one account the stage has" do
      user = described_class.keep(email: "player@example.com", password: "a long enough secret")
      expect(user).to be_persisted
      expect(user.valid_password?("a long enough secret")).to be(true)
    end

    it "changes that account instead of opening a second one" do
      described_class.keep(email: "player@example.com", password: "a long enough secret")
      described_class.keep(email: "busker@example.com", password: "another long secret")
      expect(described_class.pluck(:email)).to eq(["busker@example.com"])
      expect(described_class.first.valid_password?("another long secret")).to be(true)
    end

    it "refuses a password too short to hold" do
      expect { described_class.keep(email: "player@example.com", password: "short") }
        .to raise_error(ActiveRecord::RecordInvalid)
      expect(described_class.count).to eq(0)
    end
  end
end
