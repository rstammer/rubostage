# frozen_string_literal: true

# Sonic Pi without its GUI and without its daemon, for a server.
#
# Starts a software sound card (JACK on its dummy driver), the SuperSonic
# engine and the Spider language server on fixed ports, watches them and
# starts the whole chain again when one of them dies. With a host to stream
# to, the chain goes on: the engine's output is encoded as Opus and handed to
# mediamtx, which serves it to the browser over WebRTC. The state goes into a
# JSON file the app reads for its lamps.
#
# Sonic Pi's own daemon is built for the desktop GUI: random ports and token
# on every boot, a keep-alive every 4 s or it kills everything, no way to
# pick the audio driver. None of that helps on a server.
#
# Configuration, all from the environment:
#   SONIC_PI_ROOT   the AppImage's tree, e.g. /opt/sp/usr/share/sonic-pi
#   SONIC_PI_TOKEN  int32 the app signs its OSC messages with
#   SONIC_PI_LIBS   library path for Sonic Pi's own processes only
#   SONIC_PI_RUBY   Ruby for Spider (the AppImage brings its own)
#   SONIC_PI_ENGINE engine binary (default: native/sonic-pi-supersonic)
#   SONIC_PI_STATUS where the state is written (default /tmp/sonic-pi-headless.json)
#   STREAM_HOSTS    hosts or addresses the browser reaches the stream at,
#                   comma separated; without it nothing is streamed
#
# Plain Ruby, standard library only: it runs before and beside the app.

require "fileutils"
require "json"
require "socket"
require "time"
require "timeout"
require_relative "osc"

class SonicPiHeadless
  PORTS = {spider: 4557, gui: 4558, engine: 4556, cues: 4560, rtsp: 8554, whep: 8889, ice: 8189}.freeze
  DEFAULT_STATUS = "/tmp/sonic-pi-headless.json"
  STREAM_PATH = "stage"

  ENGINE_OPTS = %w[
    -a 1024 -m 131072 -D 0 -R 0 -l 1 -b 4096 -B 127.0.0.1 -Z 1024
    --default-bpm 60 --app-name SonicPi --max-connections 16
  ].freeze

  def initialize(env = ENV)
    @root = env.fetch("SONIC_PI_ROOT")
    @libs = env["SONIC_PI_LIBS"]
    @ruby = env.fetch("SONIC_PI_RUBY", "ruby")
    @engine = env.fetch("SONIC_PI_ENGINE", "#{@root}/app/server/native/sonic-pi-supersonic")
    @token = Integer(env.fetch("SONIC_PI_TOKEN"))
    @status_path = env.fetch("SONIC_PI_STATUS", DEFAULT_STATUS)
    @stream_hosts = env["STREAM_HOSTS"].to_s.split(",").map(&:strip).reject(&:empty?)
    @pids = {}
    @boots = 0
    @stopping = false
  end

  # What is started, in this order, as [environment, *command].
  def commands
    chain = {
      jackd: [{"LD_LIBRARY_PATH" => nil}, "jackd", "--no-realtime", "-d", "dummy", "-r", "48000", "-p", "1024"],
      engine: [sonic_pi_env, @engine, "-u", PORTS[:engine].to_s, "--tcp", PORTS[:engine].to_s, *ENGINE_OPTS,
        "--audio-driver", "JACK", "--piano-wavetable", "#{File.dirname(@engine)}/piano_wavetable.dat"],
      # The arguments the daemon passes, in its order, so a client can still
      # find port and token in the process list.
      spider: [sonic_pi_env, @ruby, "--disable=gems", "--enable-frozen-string-literal", "-E", "utf-8", "--yjit",
        "#{@root}/app/server/ruby/bin/spider-server.rb", "-u", PORTS[:spider].to_s, PORTS[:gui].to_s,
        PORTS[:engine].to_s, PORTS[:engine].to_s, PORTS[:cues].to_s, @token.to_s]
    }
    return chain unless streaming?

    chain.merge(
      mediamtx: [{"LD_LIBRARY_PATH" => nil}, "mediamtx", stream_config_path],
      stream: [{"LD_LIBRARY_PATH" => nil}, "gst-launch-1.0", "-q",
        "jackaudiosrc", "client-name=stream", "connect=auto", "port-pattern=JUCEJack:out_.*",
        "!", "audio/x-raw,channels=2", "!", "audioconvert", "!", "audioresample", "!", "audio/x-raw,rate=48000",
        "!", "opusenc", "bitrate=128000", "frame-size=20",
        "!", "rtspclientsink", "location=rtsp://127.0.0.1:#{PORTS[:rtsp]}/#{STREAM_PATH}", "protocols=tcp", "latency=0"]
    )
  end

  def streaming? = @stream_hosts.any?

  # Only what the stage needs: the encoder publishes over RTSP on loopback,
  # the browser reads over WebRTC. Its offer (WHEP) comes in on loopback too,
  # handed on by the app, so nobody reaches the stream past the app. The
  # sound itself goes out as ICE over TCP on one fixed port, which passes a
  # port mapping and a plain firewall rule.
  def stream_config
    <<~YAML
      logLevel: info
      rtmp: no
      hls: no
      srt: no
      rtsp: yes
      rtspAddress: 127.0.0.1:#{PORTS[:rtsp]}
      rtspTransports: [tcp]
      webrtc: yes
      webrtcAddress: 127.0.0.1:#{PORTS[:whep]}
      webrtcLocalUDPAddress: ""
      webrtcLocalTCPAddress: :#{PORTS[:ice]}
      webrtcAdditionalHosts: [#{@stream_hosts.join(", ")}]
      webrtcICEServers2: []
      paths:
        #{STREAM_PATH}:
          source: publisher
    YAML
  end

  def run
    %w[INT TERM].each { |sig| trap(sig) { @stopping = true } }
    listen_to_spider
    backoff = 1
    until @stopping
      started = Time.now
      boot_chain
      dead = wait_for_death
      break if @stopping

      log "#{dead} died, restarting all"
      kill_all
      backoff = (Time.now - started > 60) ? 1 : [backoff * 2, 30].min
      status("restarting", reason: "#{dead} died")
      sleep backoff
    end
  ensure
    kill_all
    status("stopped")
  end

  def status(state, extra = {})
    data = {state: state, boots: @boots, since: Time.now.utc.iso8601, pids: @pids, ports: PORTS}.merge(extra)
    File.write("#{@status_path}.tmp", JSON.generate(data))
    File.rename("#{@status_path}.tmp", @status_path)
  end

  private

  def boot_chain
    @boots += 1
    @ready = false
    status("booting")
    # A killed JACK or engine leaves its shared memory behind; the next one
    # would look ready before it is.
    Dir.glob(["/dev/shm/jack*", "/dev/shm/SuperSonic_*"]).each { |f| FileUtils.rm_rf(f) }

    start(:jackd)
    wait_until("JACK") { File.read(log_path(:jackd)).include?("non-realtime") }

    start(:engine)
    wait_until("engine") { tcp_open?(PORTS[:engine]) }

    start(:spider)
    wait_until("spider", 60) do
      ping
      sleep 0.5
      @ready
    end

    if streaming?
      File.write(stream_config_path, stream_config)
      start(:mediamtx)
      wait_until("stream server") { tcp_open?(PORTS[:rtsp]) }
      start(:stream)
    end

    status("ready")
    log "ready (boot #{@boots})"
  rescue Timeout::Error => e
    log e.message
    kill_all
    status("restarting", reason: e.message)
    sleep 5
    retry unless @stopping
  end

  def stream_config_path = "#{@status_path}.mediamtx.yml"

  def log_path(name) = "#{@status_path}.#{name}.log"

  def sonic_pi_env = {"LD_LIBRARY_PATH" => @libs}

  def start(name)
    env, *command = commands.fetch(name)
    @pids[name] = Process.spawn(env, *command, out: log_path(name), err: [:child, :out], pgroup: true)
    log "#{name} pid #{@pids[name]}"
  end

  def wait_until(what, seconds = 30)
    Timeout.timeout(seconds, Timeout::Error, "#{what} did not come up in #{seconds} s") do
      sleep 0.2 until yield
    end
  end

  def tcp_open?(port)
    TCPSocket.new("127.0.0.1", port).close
    true
  rescue SystemCallError
    false
  end

  # The name of the first child that exits.
  def wait_for_death
    until @stopping
      @pids.each do |name, pid|
        next unless reaped?(pid)

        @pids.delete(name)
        return name
      end
      sleep 0.5
    end
  end

  def kill_all
    @pids.reverse_each do |_name, pid|
      Process.kill("-TERM", pid)
    rescue Errno::ESRCH
      next
    end
    deadline = Time.now + 5
    @pids.each_value do |pid|
      sleep 0.1 until reaped?(pid) || Time.now > deadline
      next if reaped?(pid)

      begin
        Process.kill("-KILL", pid)
        Process.waitpid(pid)
      rescue SystemCallError
        next
      end
    end
    @pids.clear
  end

  def reaped?(pid)
    !Process.waitpid(pid, Process::WNOHANG).nil?
  rescue Errno::ECHILD
    true
  end

  # Spider answers on the GUI port: /ack to a ping, and errors from runs.
  def listen_to_spider
    @socket = UDPSocket.new
    @socket.bind("127.0.0.1", PORTS[:gui])
    Thread.new do
      loop do
        data, = @socket.recvfrom(65_536)
        address, args = OSC.parse(data)
        case address
        when "/ack" then @ready = true
        when "/error", "/syntax_error" then log "#{address} #{args.inspect[0, 300]}"
        end
      rescue OSC::Malformed
        next
      end
    end
  end

  def ping
    @socket.send(OSC.message("/ping", @token, "hello"), 0, "127.0.0.1", PORTS[:spider])
  end

  def log(message)
    $stdout.puts "[sonic-pi-headless] #{Time.now.strftime("%H:%M:%S")} #{message}"
    $stdout.flush
  end
end
