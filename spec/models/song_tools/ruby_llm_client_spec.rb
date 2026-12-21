require "rails_helper"
require "support/claude_api_answers"

RSpec.describe SongTools::RubyLlmClient do
  include ClaudeApiAnswers

  let(:song) { create(:song, :ready) }
  let(:calls) { [] }

  let(:tempo_tool) do
    seen = calls
    Class.new(SongTools::Tool) do
      define(name: "set_tempo", activity: "ändert das Tempo", description: "Sets the tempo.",
        input_schema: {type: "object", properties: {bpm: {type: "integer", minimum: 40}, summary: {type: "string"}}, required: ["bpm"]})

      define_method(:call) do |song, args|
        raise SongTools::Error, "too slow" if args["bpm"] < 40

        seen << [song.id, args]
        "Tempo is #{args["bpm"]}."
      end
    end
  end

  let(:toolbox) { SongTools::Toolbox.new(song, tools: [tempo_tool]) }

  subject(:client) { described_class.new(api: ClaudeApi.new(key: "sk-test", model: "claude-opus-5-5")) }

  it "offers Claude the song tools with their descriptions and schemas" do
    claude_answers("Was soll ich ändern?")
    client.call("Busker: Hallo", toolbox: toolbox)
    tool = claude_asked.first["tools"].sole
    expect(tool).to include("name" => "set_tempo", "description" => "Sets the tempo.")
    expect(tool["input_schema"]).to include("type" => "object", "required" => ["bpm"])
    expect(tool["input_schema"]["properties"]["bpm"]).to include("type" => "integer", "minimum" => 40)
  end

  it "runs the tool Claude reaches for on the song and tells Claude what came of it" do
    claude_answers({tool: "set_tempo", input: {bpm: 82, summary: "langsamer"}}, "Läuft jetzt auf 82.")
    expect(client.call("Busker: 5 BPM langsamer", toolbox: toolbox)).to eq("Läuft jetzt auf 82.")
    expect(calls).to eq([[song.id, {"bpm" => 82, "summary" => "langsamer"}]])
    expect(claude_asked.last["messages"].to_json).to include("tool_result", "Tempo is 82.")
  end

  it "says which tool is at work and writes the turns a paragraph apart" do
    claude_answers(["Mach ich.", {tool: "set_tempo", input: {bpm: 82}}], "Läuft jetzt auf 82.")
    tools = []
    pieces = []
    answer = client.call("Busker: langsamer", toolbox: toolbox, on_tool: ->(name) { tools << name }) { |piece| pieces << piece }
    expect(tools).to eq(["set_tempo"])
    expect(pieces.join).to eq("Mach ich.\n\nLäuft jetzt auf 82.")
    expect(answer).to eq("Mach ich.\n\nLäuft jetzt auf 82.")
  end

  it "tells Claude why a tool could not do it, so it can try again" do
    claude_answers({tool: "set_tempo", input: {bpm: 10}}, "Das ist zu langsam.")
    expect(client.call("Busker: auf 10", toolbox: toolbox)).to eq("Das ist zu langsam.")
    expect(calls).to be_empty
    expect(claude_asked.last["messages"].to_json).to include("too slow")
  end
end
