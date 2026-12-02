require "test_helper"

class ConfigTest < CliTest
  def config(extra = {}) = PartitaDoppiaCli::Config.new(env: @env.merge(extra))

  def test_nothing_is_set_to_begin_with
    assert_nil config.url
    assert_nil config.token
    refute config.complete?
  end

  def test_saving_writes_a_file_only_its_owner_can_read
    config.save(url: URL + "/", token: TOKEN)

    path = File.join(@config_home, "partita_doppia", "config.yml")
    assert_equal "600", format("%o", File.stat(path).mode & 0o777)
    assert_equal URL, config.url, "a trailing slash is dropped"
    assert_equal TOKEN, config.token
    assert config.complete?
  end

  def test_the_environment_wins_over_the_file
    configured!
    c = config("PD_URL" => "https://other.example.test", "PD_TOKEN" => "pd_env")
    assert_equal "https://other.example.test", c.url
    assert_equal "pd_env", c.token
  end

  def test_forgetting_removes_the_file
    configured!
    config.forget
    refute config.complete?
    refute File.exist?(File.join(@config_home, "partita_doppia", "config.yml"))
  end
end
