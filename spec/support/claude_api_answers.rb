# Canned answers of the Anthropic API, the way it streams them, and what was
# asked of it. A turn is what Claude says in one go: text, tool calls
# ({tool: "name", input: {...}}), or several of them in a list.
module ClaudeApiAnswers
  URL = "https://api.anthropic.com/v1/messages".freeze

  def claude_answers(*turns)
    @claude_requests = []
    stub_request(:post, URL)
      .with { |request| @claude_requests << request }
      .to_return(*turns.map { |turn| {status: 200, headers: {"Content-Type" => "text/event-stream"}, body: stream(Array.wrap(turn))} })
  end

  def claude_fails(status, type, message)
    stub_request(:post, URL).to_return(status: status, headers: {"Content-Type" => "application/json"},
      body: {type: "error", error: {type: type, message: message}}.to_json)
  end

  def claude_requests = @claude_requests

  # What was asked, request by request, as the API got it.
  def claude_asked = claude_requests.map { |request| JSON.parse(request.body) }

  private

  def stream(blocks)
    tool = blocks.any?(Hash)
    events = [["message_start", {message: {id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5",
                                           content: [], stop_reason: nil, usage: {input_tokens: 10, output_tokens: 1}}}]]
    blocks.each_with_index do |block, index|
      events.concat(block.is_a?(Hash) ? tool_events(block, index) : text_events(block, index))
    end
    events << ["message_delta", {delta: {stop_reason: tool ? "tool_use" : "end_turn", stop_sequence: nil}, usage: {output_tokens: 20}}]
    events << ["message_stop", {}]
    events.map { |name, data| "event: #{name}\ndata: #{data.merge(type: name).to_json}\n\n" }.join
  end

  # Text comes in two pieces, so a spec can see it arrive piece by piece.
  def text_events(text, index)
    half = text.size / 2
    [["content_block_start", {index: index, content_block: {type: "text", text: ""}}],
      *[text[0...half], text[half..]].reject(&:empty?).map { |piece| ["content_block_delta", {index: index, delta: {type: "text_delta", text: piece}}] },
      ["content_block_stop", {index: index}]]
  end

  def tool_events(call, index)
    [["content_block_start", {index: index, content_block: {type: "tool_use", id: "toolu_#{index}", name: call.fetch(:tool), input: {}}}],
      ["content_block_delta", {index: index, delta: {type: "input_json_delta", partial_json: call.fetch(:input, {}).to_json}}],
      ["content_block_stop", {index: index}]]
  end
end
