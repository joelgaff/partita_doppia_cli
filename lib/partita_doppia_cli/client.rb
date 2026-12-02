require "net/http"
require "uri"

module PartitaDoppiaCli
  # Talks to /api/v1: sends the token, reads JSON, turns an error answer into
  # an ApiError and follows a list's `Link: rel="next"` header page by page.
  class Client
    BASE = "/api/v1".freeze
    NETWORK_ERRORS = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError ].freeze

    def initialize(url:, token:)
      @url, @token = url, token
    end

    # One record (or whatever the address answers), as parsed JSON.
    def get(path, **query) = request(uri_for(path, query)).first

    # Every record of a list, following the pages; `limit` stops early.
    def list(path, limit: nil, **query)
      records, uri = [], uri_for(path, query)
      while uri
        page, response = request(uri)
        records.concat(Array(page))
        return records.first(limit) if limit && records.size >= limit
        uri = next_page(response)
      end
      records
    end

    private

    def uri_for(path, query)
      uri = URI.join(@url + "/", (BASE + path).delete_prefix("/"))
      query = query.compact.reject { |_, v| v.to_s.empty? }
      uri.query = URI.encode_www_form(query) unless query.empty?
      uri
    end

    def request(uri)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout, http.read_timeout = 10, 60
      response = http.get(uri.request_uri, "Authorization" => "Bearer #{@token}", "Accept" => "application/json",
                                           "User-Agent" => "pd/#{VERSION}")
      body = parse(response.body)
      raise error_from(response, body) unless response.is_a?(Net::HTTPSuccess)
      [ body, response ]
    rescue *NETWORK_ERRORS => e
      raise ConnectionError, "Could not reach #{uri.host}: #{e.message}"
    end

    def parse(text)
      JSON.parse(text.to_s)
    rescue JSON::ParserError
      nil
    end

    def error_from(response, body)
      error = body.is_a?(Hash) ? body["error"] : nil
      error = {} unless error.is_a?(Hash)
      ApiError.new(status: response.code.to_i, code: error["code"], message: error["message"], fields: error["fields"])
    end

    # The next page's address, when it is on the server we were given: the
    # token is never sent anywhere else.
    def next_page(response)
      link = response["Link"].to_s[/<([^>]+)>;\s*rel="next"/, 1] or return nil
      uri, home = URI.parse(link), URI.parse(@url)
      [ uri.scheme, uri.host, uri.port ] == [ home.scheme, home.host, home.port ] ? uri : nil
    rescue URI::InvalidURIError
      nil
    end
  end
end
