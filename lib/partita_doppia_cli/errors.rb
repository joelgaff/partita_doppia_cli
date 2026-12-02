module PartitaDoppiaCli
  class Error < StandardError; end

  # No address or token yet.
  class NotConfigured < Error
    def message = "Not set up yet. Run `pd configure` (or set PD_URL and PD_TOKEN)."
  end

  # The command was given something it can't use, found before asking the server.
  class UsageError < Error; end

  # The server could not be reached at all.
  class ConnectionError < Error; end

  # The API answered with an error; `code` and the message are its own.
  class ApiError < Error
    attr_reader :status, :code, :fields

    def initialize(status:, code: nil, message: nil, fields: nil)
      @status, @code, @fields = status, code, fields
      super(message || "The server answered #{status}.")
    end

    def to_h = { "error" => { "code" => code, "message" => message, "fields" => fields, "status" => status }.compact }
  end
end
