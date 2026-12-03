$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "partita_doppia_cli"
require "minitest/autorun"
require "webmock/minitest"
require "tmpdir"
require "stringio"

class CliTest < Minitest::Test
  URL   = "https://books.example.test".freeze
  TOKEN = ("pd_" + "a" * 40).freeze

  # Every test gets an empty config directory and no settings from the environment.
  def setup
    @config_home = Dir.mktmpdir
    @env = { "XDG_CONFIG_HOME" => @config_home }
  end

  def teardown = FileUtils.remove_entry(@config_home)

  def configured!
    PartitaDoppiaCli::Config.new(env: @env).save(url: URL, token: TOKEN)
  end

  def stub_api(path, body: {}, status: 200, headers: {}, query: nil)
    stub = stub_request(:get, URL + "/api/v1" + path).with(headers: { "Authorization" => "Bearer #{TOKEN}" })
    stub = stub.with(query: query) if query
    stub.to_return(status: status, body: JSON.generate(body), headers: { "Content-Type" => "application/json" }.merge(headers))
  end

  def stub_write(verb, path, body: nil, status: 200, answer: {})
    stub = stub_request(verb, URL + "/api/v1" + path).with(headers: { "Authorization" => "Bearer #{TOKEN}", "Content-Type" => "application/json" })
    stub = stub.with(body: body) if body
    stub.to_return(status: status, body: (answer && JSON.generate(answer)).to_s, headers: { "Content-Type" => "application/json" })
  end

  # Run `pd <args>`; returns [stdout, stderr, exit status].
  def pd(*args, stdin: "")
    out, err = StringIO.new, StringIO.new
    status = PartitaDoppiaCli::CLI.run(args, env: @env, out: out, err: err, input: StringIO.new(stdin))
    [ out.string, err.string, status ]
  end
end
