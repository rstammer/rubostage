# Who answers when the stage asks an AI: Claude over the Anthropic API where
# a key is set, the local Claude Code otherwise. Both kinds of client answer
# the same calls and fail with Ai::Failed.
module Ai
  class Failed < StandardError; end

  module_function

  def api? = Rails.configuration.x.ai.api_key.present?

  # Answers #call(prompt) with text: for the sheet and the arrangement.
  def writer = api? ? ClaudeApi.new : ClaudeCli.new

  # Answers #call(prompt, toolbox:, on_tool:) with text, using the song
  # tools on the way: for the chat.
  def chat = api? ? SongTools::RubyLlmClient.new : SongTools::ClaudeCliClient.new
end
