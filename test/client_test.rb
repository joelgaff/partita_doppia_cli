require "test_helper"

class ClientTest < CliTest
  def client = PartitaDoppiaCli::Client.new(url: URL, token: TOKEN)

  def test_get_sends_the_token_and_reads_json
    stub_api("/me", body: { user: { name: "Joel" } })
    assert_equal({ "user" => { "name" => "Joel" } }, client.get("/me"))
  end

  def test_get_sends_options_as_a_query_dropping_blanks
    stub_api("/invoices", query: { "status" => "overdue" }, body: [])
    assert_equal [], client.get("/invoices", status: "overdue", contact_id: nil)
  end

  def test_an_error_carries_the_api_s_own_words
    stub_api("/me", status: 401, body: { error: { code: "unauthorized", message: "Send an API token." } })
    error = assert_raises(PartitaDoppiaCli::ApiError) { client.get("/me") }
    assert_equal 401, error.status
    assert_equal "unauthorized", error.code
    assert_equal "Send an API token.", error.message
  end

  def test_an_error_that_is_not_json_still_says_something
    stub_request(:get, URL + "/api/v1/me").to_return(status: 502, body: "<html>Bad gateway</html>")
    error = assert_raises(PartitaDoppiaCli::ApiError) { client.get("/me") }
    assert_equal 502, error.status
    assert_match(/502/, error.message)
  end

  def test_a_server_that_is_not_there_says_so
    stub_request(:get, URL + "/api/v1/me").to_raise(Errno::ECONNREFUSED)
    error = assert_raises(PartitaDoppiaCli::ConnectionError) { client.get("/me") }
    assert_match(/books\.example\.test/, error.message)
  end

  def test_a_list_follows_the_next_link_to_the_end
    stub_api("/contacts", body: [ { id: 1 }, { id: 2 } ],
             headers: { "Link" => %(<#{URL}/api/v1/contacts?page=2>; rel="next"), "X-Total-Count" => "3" })
    stub_api("/contacts", query: { "page" => "2" }, body: [ { id: 3 } ])

    assert_equal [ 1, 2, 3 ], client.list("/contacts").map { |c| c["id"] }
  end

  def test_a_list_can_stop_at_a_limit
    stub_api("/contacts", body: [ { id: 1 }, { id: 2 } ],
             headers: { "Link" => %(<#{URL}/api/v1/contacts?page=2>; rel="next") })

    assert_equal [ 1 ], client.list("/contacts", limit: 1).map { |c| c["id"] }
  end

  def test_a_next_link_to_another_host_is_not_followed
    stub_api("/contacts", body: [ { id: 1 } ], headers: { "Link" => %(<https://elsewhere.example.test/api/v1/contacts?page=2>; rel="next") })
    assert_equal [ 1 ], client.list("/contacts").map { |c| c["id"] }
  end
end
