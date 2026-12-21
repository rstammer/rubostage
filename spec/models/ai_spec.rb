require "rails_helper"

RSpec.describe Ai do
  around do |example|
    before = Rails.configuration.x.ai.api_key
    example.run
  ensure
    Rails.configuration.x.ai.api_key = before
  end

  context "on a laptop, without a key" do
    before { Rails.configuration.x.ai.api_key = nil }

    it "asks the local Claude Code, on the player's subscription" do
      expect(described_class.writer).to be_a(ClaudeCli)
      expect(described_class.chat).to be_a(SongTools::ClaudeCliClient)
    end
  end

  context "where a key for the Anthropic API is set" do
    before { Rails.configuration.x.ai.api_key = "sk-test" }

    it "asks Claude over the API" do
      expect(described_class.writer).to be_a(ClaudeApi)
      expect(described_class.chat).to be_a(SongTools::RubyLlmClient)
    end
  end

  it "is what the writers and the chat ask by default" do
    Rails.configuration.x.ai.api_key = "sk-test"
    expect(SheetWriter.new.instance_variable_get(:@client)).to be_a(ClaudeApi)
    expect(ArrangementWriter.new.instance_variable_get(:@client)).to be_a(ClaudeApi)
    expect(SongChat.new(build(:song, :ready)).instance_variable_get(:@client)).to be_a(SongTools::RubyLlmClient)
  end

  it "counts a failure of the local Claude Code as its own" do
    expect(ClaudeCli::Failed.new).to be_a(described_class::Failed)
  end
end
