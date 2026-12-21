require "rails_helper"
require "tmpdir"

RSpec.describe SonicPiHeadless do
  let(:dir) { Dir.mktmpdir }
  let(:env) do
    {"SONIC_PI_ROOT" => "/opt/sp/usr/share/sonic-pi", "SONIC_PI_LIBS" => "/opt/sp/usr/lib",
     "SONIC_PI_RUBY" => "/opt/sp/usr/ruby/bin/ruby", "SONIC_PI_TOKEN" => "1234567",
     "SONIC_PI_STATUS" => File.join(dir, "status.json")}
  end
  let(:headless) { described_class.new(env) }

  after { FileUtils.rm_rf(dir) }

  def command(name) = headless.commands.fetch(name)

  it "starts the sound card, the engine and the language server, in that order" do
    expect(headless.commands.keys).to eq(%i[jackd engine spider])
  end

  it "runs JACK on its dummy driver, without Sonic Pi's libraries" do
    env, *argv = command(:jackd)
    expect(argv).to eq(%w[jackd --no-realtime -d dummy -r 48000 -p 1024])
    expect(env).to eq("LD_LIBRARY_PATH" => nil)
  end

  it "points the engine at JACK, on its fixed port" do
    env, binary, *args = command(:engine)
    expect(binary).to eq("/opt/sp/usr/share/sonic-pi/app/server/native/sonic-pi-supersonic")
    expect(args.each_cons(2)).to include(%w[--audio-driver JACK], %w[-u 4556], %w[--tcp 4556])
    expect(env).to eq("LD_LIBRARY_PATH" => "/opt/sp/usr/lib")
  end

  # The app's client reads port and token from these arguments when it looks
  # for Sonic Pi in the process list, so they keep the daemon's order.
  it "starts the language server with the ports and the token as the daemon would" do
    _env, ruby, *args = command(:spider)
    expect(ruby).to eq("/opt/sp/usr/ruby/bin/ruby")
    script = args.index { |arg| arg.end_with?("spider-server.rb") }
    expect(args[script..]).to eq(%w[/opt/sp/usr/share/sonic-pi/app/server/ruby/bin/spider-server.rb -u 4557 4558 4556 4556 4560 1234567])
  end

  it "wants a token" do
    expect { described_class.new(env.except("SONIC_PI_TOKEN")) }.to raise_error(KeyError)
  end

  context "with a host to stream to" do
    before { env["STREAM_HOSTS"] = "stage.example, 192.0.2.7" }

    it "adds the stream server and the encoder after Sonic Pi" do
      expect(headless.commands.keys).to eq(%i[jackd engine spider mediamtx stream])
    end

    it "encodes the engine's output as Opus and hands it to the stream server" do
      _env, *argv = command(:stream)
      line = argv.join(" ")
      expect(argv.first).to eq("gst-launch-1.0")
      expect(line).to include("jackaudiosrc", "JUCEJack:out_.*", "opusenc", "rtsp://127.0.0.1:8554/stage")
    end

    it "tells the stream server which hosts the browser reaches it at" do
      config = headless.stream_config
      expect(config).to include("webrtcAdditionalHosts: [stage.example, 192.0.2.7]")
      expect(config).to include("webrtcLocalTCPAddress: :8189", "rtspAddress: 127.0.0.1:8554")
      # Offers come in through the app, so its login guards the sound too.
      expect(config).to include("webrtcAddress: 127.0.0.1:8889")
    end

    it "starts the stream server on the config it wrote" do
      _env, *argv = command(:mediamtx)
      expect(argv).to eq(["mediamtx", File.join(dir, "status.json.mediamtx.yml")])
    end
  end

  it "writes its state where the app reads it" do
    headless.status("booting")
    written = JSON.parse(File.read(env["SONIC_PI_STATUS"]))
    expect(written).to include("state" => "booting", "boots" => 0)
    expect(written["ports"]).to include("spider" => 4557)
  end
end
