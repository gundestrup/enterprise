# frozen_string_literal: true

require "net/http"

# Fetches a web page whose address a user typed. The server can reach more than
# the user can, so it only connects to public addresses:
#
# - The host's addresses are looked up once, all of them must be public, and the
#   connection goes to the one that was checked. A name that changes its answer
#   between the check and the connection (DNS rebinding) gains nothing.
# - Every redirect is checked in the same way.
# - Only IPv4: devices on a home or office network can have public IPv6 addresses.
# - Only http and https on their own ports, no proxy, and limits on size and time.
class RecipePage
  class Error < StandardError; end
  # Not an address on the public web. Says nothing about what is there.
  class AddressRefused < Error; end

  MAX_BYTES = 3.megabytes
  MAX_REDIRECTS = 4
  TIMEOUT = 5 # seconds without an answer
  TOTAL_TIMEOUT = 12
  HEADERS = { "User-Agent" => "Mozilla/5.0 (compatible; RecipeImport/1.0)", "Accept" => "text/html" }.freeze

  # https://www.iana.org/assignments/iana-ipv4-special-registry
  NOT_PUBLIC = %w[0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24
    192.0.2.0/24 192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24 224.0.0.0/4
    240.0.0.0/4].map { IPAddr.new(it) }.freeze

  FAILURES = [ SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError,
    Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError, Zlib::Error ].freeze

  def self.fetch(address)
    new.fetch(address)
  end

  # The page's source in UTF-8.
  def fetch(address)
    Timeout.timeout(TOTAL_TIMEOUT) do
      uri = parse(address)
      (MAX_REDIRECTS + 1).times do
        body, location = get(uri)
        return body if body

        uri = parse(URI.join(uri, escape(location)).to_s)
      end
      raise Error, "too many redirects"
    end
  rescue URI::Error
    raise AddressRefused, "not an address"
  rescue *FAILURES => error
    raise Error, error.class.name
  end

  private

  def parse(address)
    address = escape(address.to_s.strip)
    address = "https://#{address}" unless address.match?(%r{\A[a-z][a-z0-9+.-]*://}i)
    uri = URI.parse(address)
    raise AddressRefused, "not a web address" unless uri.is_a?(URI::HTTP) && uri.hostname.present?
    raise AddressRefused, "sign-in or port" if uri.userinfo || !allowed_port?(uri)

    uri
  end

  # Addresses are often copied with æ, ø and å in them.
  def escape(address)
    address.gsub(/[^[:ascii:]]/) { ERB::Util.url_encode(it) }
  end

  def allowed_port?(uri)
    uri.port == uri.default_port
  end

  # The address to connect to, when every one the name has is public.
  def checked_ip(host)
    ips = Addrinfo.getaddrinfo(host, nil, :INET, :STREAM).map(&:ip_address).uniq
    raise AddressRefused, "not public" unless ips.any? && ips.all? { public_ip?(it) }

    ips.first
  end

  def public_ip?(ip)
    address = IPAddr.new(ip)
    address.ipv4? && NOT_PUBLIC.none? { it.include?(address) }
  end

  # Returns the source, or nil and where the page has moved to.
  def get(uri)
    ip = checked_ip(uri.hostname)
    http = Net::HTTP.new(uri.hostname, uri.port, nil) # nil: no proxy from the environment
    http.ipaddr = ip
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = http.read_timeout = http.write_timeout = TIMEOUT
    http.max_retries = 0

    http.start do
      http.request(Net::HTTP::Get.new(uri, HEADERS)) do |response|
        case response
        when Net::HTTPRedirection
          return nil, response["location"] || raise(Error, "redirect to nowhere")
        when Net::HTTPSuccess
          raise Error, "not a page" unless response.content_type.in?(%w[text/html application/xhtml+xml])

          return read(response), nil
        else
          raise Error, "status #{response.code}"
        end
      end
    end
  end

  # Counts what is unpacked, so that a small compressed answer cannot fill the memory.
  def read(response)
    body = +"".b
    response.read_body do |part|
      body << part
      raise Error, "too large" if body.bytesize > MAX_BYTES
    end

    charset = response.type_params["charset"] || body[/<meta[^>]{0,200}charset=["']?([\w-]+)/i, 1]
    encoding = Encoding.find(charset.to_s.delete(%("'))) rescue Encoding::UTF_8
    body.force_encoding(encoding).encode(Encoding::UTF_8, invalid: :replace, undef: :replace).scrub
  end
end
