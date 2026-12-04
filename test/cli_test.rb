require "test_helper"

class CliCommandsTest < CliTest
  def test_version
    out, _, status = pd("version")
    assert_equal "pd #{PartitaDoppiaCli::VERSION}\n", out
    assert_equal 0, status
  end

  def test_a_command_before_configuring_says_what_to_do
    out, err, status = pd("me")
    assert_empty out
    assert_match(/pd configure/, err)
    assert_equal 1, status
  end

  def test_configure_asks_for_the_address_and_token_checks_them_and_saves
    stub_api("/me", body: { user: { name: "Joel", email_address: "j@example.test" }, token: { name: "Laptop", scope: "read" } })

    out, _, status = pd("configure", stdin: "#{URL}\n#{TOKEN}\n")

    assert_equal 0, status
    assert_match(/Signed in as Joel/, out)
    refute_includes out, TOKEN
    assert PartitaDoppiaCli::Config.new(env: @env).complete?
  end

  # A terminal: keys arrive one at a time and nothing is echoed unless the command prints it.
  class Keyboard < StringIO
    def tty? = true
    def getch = getc
  end

  def test_at_a_terminal_the_token_shows_as_dots
    stub_api("/me", body: { user: { name: "Joel" }, token: { name: "Laptop", scope: "read" } })
    out, err = StringIO.new, StringIO.new
    keys = Keyboard.new("#{URL}\n#{TOKEN}xy\u007F\b\r")   # two slips, rubbed out with delete and backspace

    status = PartitaDoppiaCli::CLI.run([ "configure" ], env: @env, out: out, err: err, input: keys)

    assert_equal [ 0, "" ], [ status, err.string ]
    assert_includes out.string, "API token: " + "•" * TOKEN.length + "••\b \b\b \b\n"
    refute_includes out.string, TOKEN
    assert_equal TOKEN, PartitaDoppiaCli::Config.new(env: @env).token
  end

  def test_ctrl_c_at_the_token_stops_and_saves_nothing
    out, err = StringIO.new, StringIO.new
    status = PartitaDoppiaCli::CLI.run([ "configure" ], env: @env, out: out, err: err, input: Keyboard.new("#{URL}\npd_ab\u0003"))

    assert_equal 1, status
    assert_match(/Stopped/, err.string)
    refute PartitaDoppiaCli::Config.new(env: @env).complete?
  end

  def test_configure_saves_nothing_when_the_token_is_refused
    stub_api("/me", status: 401, body: { error: { code: "unauthorized", message: "Send an API token." } })

    _, err, status = pd("configure", stdin: "#{URL}\n#{TOKEN}\n")

    assert_equal 1, status
    assert_match(/Send an API token/, err)
    refute PartitaDoppiaCli::Config.new(env: @env).complete?
  end

  def test_me_says_who_and_what_the_token_may_do
    configured!
    stub_api("/me", body: { user: { id: 1, name: "Joel", email_address: "j@example.test" }, token: { id: 2, name: "Laptop", scope: "read" } })

    out, _, status = pd("me")

    assert_equal 0, status
    assert_match(/Joel/, out)
    assert_match(/Laptop/, out)
    assert_match(/read/, out)
  end

  def test_json_prints_what_the_api_sent
    configured!
    body = { "id" => 7, "name" => "Books", "financial_year_end_month" => 12, "lock_date" => nil }
    stub_api("/organization", body: body)

    out, _, status = pd("organization", "--json")

    assert_equal 0, status
    assert_equal body, JSON.parse(out)
  end

  def test_an_api_error_goes_to_stderr_with_a_failing_status
    configured!
    stub_api("/me", status: 401, body: { error: { code: "unauthorized", message: "Send an API token." } })

    out, err, status = pd("me")

    assert_empty out
    assert_match(/Send an API token/, err)
    assert_equal 1, status
  end

  def test_an_api_error_as_json_when_json_was_asked_for
    configured!
    stub_api("/me", status: 401, body: { error: { code: "unauthorized", message: "Send an API token." } })

    _, err, status = pd("me", "--json")

    assert_equal "unauthorized", JSON.parse(err).dig("error", "code")
    assert_equal 1, status
  end
end
