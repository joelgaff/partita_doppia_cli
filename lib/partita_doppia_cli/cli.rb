require "thor"

module PartitaDoppiaCli
  class CLI < Thor
    # Run `pd <args>` and return the exit status. Everything the command reads
    # or prints goes through what is passed here, which is how the tests drive it.
    def self.run(args, env: ENV, out: $stdout, err: $stderr, input: $stdin)
      start(args, io: { env: env, out: out, err: err, input: input })
      0
    rescue Error => e
      err.puts(args.include?("--json") && e.is_a?(ApiError) ? JSON.pretty_generate(e.to_h) : e.message)
      1
    rescue SystemExit => e
      e.status
    end

    def self.exit_on_failure? = true

    class_option :json, type: :boolean, desc: "Print what the API sent, as JSON"

    def initialize(args = [], local_options = {}, config = {})
      super
      @io = config[:io] || { env: ENV, out: $stdout, err: $stderr, input: $stdin }
    end

    desc "version", "Print pd's version"
    def version = say("pd #{VERSION}")

    desc "configure", "Set the address of your books and an API token"
    long_desc "Asks for the address (e.g. https://books.example.com) and a token made under Settings, API tokens. " \
              "Checks them against the server before saving."
    def configure
      url   = ask_for("Address of your books: ")
      token = ask_for("API token: ")
      me = Client.new(url: Config.new(env: {}).send(:clean_url, url), token: token).get("/me")
      config.save(url: url, token: token)
      say "Signed in as #{me.dig('user', 'name') || me.dig('user', 'email_address')} (#{me.dig('token', 'scope')} token \"#{me.dig('token', 'name')}\")."
      say "Saved to #{config.path}."
    end

    desc "me", "Who the token acts as and what it may do"
    def me = show(client.get("/me"))

    desc "organization", "The organization the token belongs to"
    def organization = show(client.get("/organization"))

    private

    def config = @config ||= Config.new(env: @io[:env])

    def client
      raise NotConfigured unless config.complete?
      @client ||= Client.new(url: config.url, token: config.token)
    end

    def say(line = "") = @io[:out].puts(line)

    def ask_for(prompt)
      @io[:out].print(prompt)
      @io[:input].gets.to_s.strip
    end

    def show(record)
      options[:json] ? say(JSON.pretty_generate(record)) : Output.record(record).each { |line| say(line) }
    end
  end
end
