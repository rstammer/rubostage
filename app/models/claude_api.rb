# Asks Claude over the Anthropic API, through RubyLLM, with the app's own
# key: for a stage on a server, where there is no local Claude Code to ask.
# Answers #call the way ClaudeCli does.
class ClaudeApi
  # Room for a sheet or an arrangement many times over, far below what a
  # model could write.
  MAX_TOKENS = 16_000

  def initialize(key: Rails.configuration.x.ai.api_key, model: Rails.configuration.x.ai.model, retries: nil)
    @key = key
    @model = model
    @retries = retries
  end

  # tools are RubyLLM tools Claude may use on the way to its answer. With a
  # block, the answer comes in pieces as Claude writes it, and on_tool hears
  # the name of each tool Claude reaches for. The answer is always streamed,
  # so a long one does not run into a timeout.
  def call(prompt, tools: [], on_tool: nil)
    raise Ai::Failed, "no key for the Anthropic API" if @key.blank?

    text = +""
    new_turn = false
    chat = chat_with(tools)
    chat.before_tool_call do |tool_call|
      new_turn = true
      on_tool&.call(tool_call.name.to_s)
    end
    answer = chat.ask(prompt) do |chunk|
      piece = chunk.content.to_s
      next if piece.empty?

      # Everything Claude writes, across the turns around its tool calls,
      # a paragraph apart.
      piece = "\n\n#{piece}" if new_turn && !text.empty?
      new_turn = false
      text << piece
      yield piece if block_given?
    end
    text.presence || answer.content.to_s
  rescue RubyLLM::Error, Faraday::Error => e
    raise Ai::Failed, "Claude API: #{e.message}"
  end

  private

  def chat_with(tools)
    chat = context.chat(model: @model, provider: :anthropic).with_max_output_tokens(MAX_TOKENS)
    tools.any? ? chat.with_tools(*tools) : chat
  end

  # The key travels with the call instead of sitting in RubyLLM's global
  # configuration.
  def context
    RubyLLM.context do |config|
      config.anthropic_api_key = @key
      config.max_retries = @retries if @retries
    end
  end
end
