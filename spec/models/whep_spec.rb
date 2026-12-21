require "rails_helper"
require "socket"

RSpec.describe Whep do
  # A stream server of a few lines: it takes one request and answers it.
  def serving(status_line, body)
    server = TCPServer.new("127.0.0.1", 0)
    thread = Thread.new do
      client = server.accept
      head = +""
      head << client.gets until head.end_with?("\r\n\r\n")
      @request = head + client.read(head[/content-length: (\d+)/i, 1].to_i)
      client.write("HTTP/1.1 #{status_line}\r\nContent-Type: application/sdp\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
      client.close
    end
    yield server.addr[1]
  ensure
    thread&.join(2)
    server&.close
  end

  it "posts the offer to the stream on this machine and returns the answer" do
    serving("201 Created", "v=0 answer") do |port|
      expect(described_class.answer("v=0 offer", port: port)).to eq("v=0 answer")
    end
    expect(@request).to start_with("POST /stage/whep HTTP/1.1")
    expect(@request).to match(/content-type: application\/sdp/i)
    expect(@request).to end_with("v=0 offer")
  end

  it "is unavailable while the stream has nothing to send" do
    serving("404 Not Found", "") do |port|
      expect { described_class.answer("v=0 offer", port: port) }.to raise_error(Whep::Unavailable)
    end
  end

  it "is unavailable when no stream server runs" do
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }
    expect { described_class.answer("v=0 offer", port: port) }.to raise_error(Whep::Unavailable)
  end
end
