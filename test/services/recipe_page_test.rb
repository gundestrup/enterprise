# frozen_string_literal: true

require "test_helper"

class RecipePageTest < ActiveSupport::TestCase
  # Lets the test's own server through, and nothing else on this machine.
  class LocalPage < RecipePage
    def initialize(port) = @port = port

    private

    def allowed_port?(uri) = uri.port == @port || super
    def public_ip?(ip) = ip == "127.0.0.1" || super
  end

  test "refuses addresses that are not on the public web" do
    %w[
      http://127.0.0.1/ http://localhost/ http://2130706433/ http://0x7f.0.0.1/ http://127.1/ http://0.0.0.0/
      http://10.0.0.1/ http://172.16.0.1/ http://172.31.255.255/ http://192.168.1.1/ http://100.64.0.1/
      http://169.254.169.254/latest/meta-data/ http://224.0.0.1/ http://255.255.255.255/
      ftp://example.com/ file:///etc/passwd javascript:alert(1) gopher://example.com/
      https://example.com:8443/ http://example.com:22/ http://user:secret@example.com/ https:// https://exa\ mple.com/
    ].each do |address|
      assert_raises(RecipePage::AddressRefused, address) { RecipePage.fetch(address) }
    end
  end

  # Fails as a name that does not exist or as refused, but never connects.
  test "does not connect over IPv6" do
    %w[http://[::1]/ http://[::ffff:127.0.0.1]/ http://[fd00::1]/].each do |address|
      assert_raises(RecipePage::Error, address) { RecipePage.fetch(address) }
    end
  end

  test "refuses a name when any of its addresses is internal" do
    with_addresses("93.184.215.14", "192.168.1.1") do
      assert_raises(RecipePage::AddressRefused) { RecipePage.fetch("https://example.com/") }
    end
  end

  test "connects to the address that was checked, and looks it up once" do
    serve("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n\r\nhello") do |port, requests|
      lookups = with_addresses("127.0.0.1") do
        assert_equal "hello", LocalPage.new(port).fetch("http://recipes.example:#{port}/a?b=ø")
      end
      assert_equal 1, lookups
      assert_match(%r{\AGET /a\?b=%C3%B8 }, requests.first)
      assert_match(/^Host: recipes\.example/i, requests.first)
    end
  end

  test "follows a redirect, but not to an internal address" do
    serve("HTTP/1.1 302 Found\r\nLocation: /new\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n\r\nmoved") do |port, requests|
      assert_equal "moved", LocalPage.new(port).fetch("http://127.0.0.1:#{port}/old")
      assert_match(%r{\AGET /new }, requests.second)
    end

    serve("HTTP/1.1 302 Found\r\nLocation: http://192.168.1.1/\r\n\r\n") do |port|
      assert_raises(RecipePage::AddressRefused) { LocalPage.new(port).fetch("http://127.0.0.1:#{port}/") }
    end
  end

  test "gives up on endless redirects" do
    serve(*[ "HTTP/1.1 302 Found\r\nLocation: /again\r\n\r\n" ] * 6) do |port, requests|
      assert_raises(RecipePage::Error) { LocalPage.new(port).fetch("http://127.0.0.1:#{port}/") }
      assert_equal RecipePage::MAX_REDIRECTS + 1, requests.size
    end
  end

  test "refuses other files, errors and pages that are too large when unpacked" do
    packed = ActiveSupport::Gzip.compress("a" * (RecipePage::MAX_BYTES + 1))
    [
      "HTTP/1.1 200 OK\r\nContent-Type: application/pdf\r\n\r\n%PDF",
      "HTTP/1.1 403 Forbidden\r\nContent-Type: text/html\r\n\r\nno",
      "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Encoding: gzip\r\nContent-Length: #{packed.bytesize}\r\n\r\n".b + packed,
      "not http"
    ].each do |answer|
      serve(answer) do |port|
        error = assert_raises(RecipePage::Error) { LocalPage.new(port).fetch("http://127.0.0.1:#{port}/") }
        assert_not_kind_of RecipePage::AddressRefused, error
      end
    end
  end

  test "reads other encodings" do
    [ "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=iso-8859-1\r\n\r\n".b + "sm\xF8r".b,
      "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n\r\n<meta charset=\"iso-8859-1\">".b + "sm\xF8r".b ].each do |answer|
      serve(answer) do |port|
        assert_match(/smør\z/, LocalPage.new(port).fetch("http://127.0.0.1:#{port}/"))
      end
    end
  end

  private

  # Gives one answer to each connection.
  def serve(*answers)
    server = TCPServer.new("127.0.0.1", 0)
    requests = []
    thread = Thread.new do
      answers.each do |answer|
        client = server.accept
        requests << client.readpartial(4096)
        client.write(answer)
      rescue SystemCallError
        nil # the fetcher hung up, as it should when an answer is too large
      ensure
        client&.close
      end
    rescue IOError
      nil # closed below
    end
    yield server.addr[1], requests
  ensure
    thread&.kill
    server&.close
  end

  # Answers name lookups with +ips+. Returns how many there were.
  def with_addresses(*ips)
    lookups = 0
    original = Addrinfo.method(:getaddrinfo)
    Addrinfo.define_singleton_method(:getaddrinfo) do |*|
      lookups += 1
      ips.map { Addrinfo.tcp(it, 0) }
    end
    yield
    lookups
  ensure
    Addrinfo.define_singleton_method(:getaddrinfo, original)
  end
end
