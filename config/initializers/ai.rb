# Who answers when the stage asks an AI. With a key for the Anthropic API
# (a stage on a server) Claude is asked over the API; without one, the local
# Claude Code is, on the player's own subscription.
Rails.application.config.x.ai = ActiveSupport::OrderedOptions.new.tap do |ai|
  ai.api_key = ENV["ANTHROPIC_API_KEY"].presence
  ai.model = ENV.fetch("AI_MODEL", "claude-opus-5-5")
end
