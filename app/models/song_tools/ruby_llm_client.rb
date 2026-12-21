# The chat client for a stage with a key for the Anthropic API: Claude gets
# each song tool as a RubyLLM tool and uses it in this process, where the
# playing state lives. The other one is ClaudeCliClient.
class SongTools::RubyLlmClient
  def initialize(api: ClaudeApi.new)
    @api = api
  end

  def call(prompt, toolbox:, on_tool: nil, &on_text)
    @api.call(prompt, tools: toolbox.tools.map { |tool| wrap(tool, toolbox) }, on_tool: on_tool, &on_text)
  end

  private

  # A song tool as RubyLLM knows tools: same name, description and schema.
  # What the tool cannot do goes back to Claude as its answer, so Claude can
  # try again.
  def wrap(tool, toolbox)
    Class.new(RubyLLM::Tool) do
      description tool.description
      parameters tool.input_schema
      define_singleton_method(:tool_name) { tool.tool_name }

      define_method(:execute) do |**args|
        toolbox.run(tool.tool_name, args)
      rescue SongTools::Error => e
        {error: e.message}
      end
    end.new
  end
end
