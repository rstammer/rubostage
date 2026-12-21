require "rails_helper"
require "support/claude_api_answers"

RSpec.describe ClaudeApi do
  include ClaudeApiAnswers

  subject(:api) { described_class.new(key: "sk-test", model: "claude-opus-5-5") }

  it "asks Claude over the Anthropic API and gives back what it says" do
    claude_answers("Am, F, C und G.")
    expect(api.call("Welche Akkorde?")).to eq("Am, F, C und G.")
    expect(claude_asked.first).to include("model" => "claude-opus-5-5")
    expect(claude_asked.first["messages"].to_json).to include("Welche Akkorde?")
    expect(claude_requests.first.headers["X-Api-Key"]).to eq("sk-test")
  end

  it "hands the answer over in pieces as it is written" do
    claude_answers("Am, F, C und G.")
    pieces = []
    api.call("Welche Akkorde?") { |piece| pieces << piece }
    expect(pieces.size).to be > 1
    expect(pieces.join).to eq("Am, F, C und G.")
  end

  it "leaves room for a long answer without asking for all a model can write" do
    claude_answers("ok")
    api.call("Schreib ein Arrangement.")
    expect(claude_asked.first["max_tokens"]).to eq(described_class::MAX_TOKENS)
  end

  it "fails the way the other clients do when the key is wrong" do
    claude_fails(401, "authentication_error", "invalid x-api-key")
    expect { api.call("Hallo") }.to raise_error(Ai::Failed, /invalid x-api-key/)
  end

  it "fails the same way when the API has no room" do
    claude_fails(529, "overloaded_error", "Overloaded")
    expect { described_class.new(key: "sk-test", model: "claude-opus-5-5", retries: 0).call("Hallo") }.to raise_error(Ai::Failed)
  end

  it "fails without a key instead of asking" do
    expect { described_class.new(key: nil, model: "claude-opus-5-5").call("Hallo") }.to raise_error(Ai::Failed, /key/i)
  end
end
