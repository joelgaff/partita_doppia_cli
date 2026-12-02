require "test_helper"

# Writing: `pd <resource> create field=value ...`, `update ID field=value ...`, `delete ID`.
class WritesTest < CliTest
  def setup
    super
    configured!
  end

  def stub_write(verb, path, body: nil, status: 200, answer: {})
    stub = stub_request(verb, URL + "/api/v1" + path).with(headers: { "Authorization" => "Bearer #{TOKEN}", "Content-Type" => "application/json" })
    stub = stub.with(body: body) if body
    stub.to_return(status: status, body: (answer && JSON.generate(answer)).to_s, headers: { "Content-Type" => "application/json" })
  end

  def test_create_sends_the_fields_as_json_and_prints_what_was_made
    stub_write(:post, "/contacts", body: { "name" => "Birch Co", "kind" => "vendor" }, status: 201, answer: { "id" => 9, "name" => "Birch Co", "kind" => "vendor" })

    out, _, status = pd("contacts", "create", "name=Birch Co", "kind=vendor")

    assert_equal 0, status
    assert_match(/^id\s+9$/, out)
    assert_match(/^name\s+Birch Co$/, out)
  end

  def test_update_sends_only_what_was_given
    stub_write(:patch, "/contacts/9", body: { "email" => "ap@birch.example" }, answer: { "id" => 9, "email" => "ap@birch.example" })
    out, _, status = pd("contacts", "update", "9", "email=ap@birch.example", "--json")
    assert_equal 0, status
    assert_equal "ap@birch.example", JSON.parse(out)["email"]
  end

  def test_values_keep_their_type_true_false_null_and_numbers_stay_text_unless_json
    stub_write(:patch, "/accounts/3", body: { "archived" => true, "code" => "0455", "description" => nil }, answer: { "id" => 3 })
    assert_equal 0, pd("accounts", "update", "3", "archived=true", "code=0455", "description=null").last
  end

  def test_data_takes_a_whole_json_body_for_what_has_lists_inside
    body = { "name" => "Region", "options" => [ { "name" => "North" }, { "name" => "South" } ] }
    stub_write(:post, "/tracking_categories", body: body, status: 201, answer: body.merge("id" => 4))
    assert_equal 0, pd("tracking-categories", "create", "--data", JSON.generate(body)).last
  end

  def test_data_from_standard_input_and_fields_on_top
    stub_write(:post, "/contacts", body: { "name" => "Piped", "kind" => "customer" }, status: 201, answer: { "id" => 5 })
    assert_equal 0, pd("contacts", "create", "--data", "-", "kind=customer", stdin: '{"name":"Piped"}').last
  end

  def test_delete_answers_quietly
    stub_write(:delete, "/contacts/9", status: 204, answer: nil)
    out, _, status = pd("contacts", "delete", "9")
    assert_equal [ "Deleted.\n", 0 ], [ out, status ]
    out, = pd("contacts", "delete", "9", "--json")
    assert_equal({ "deleted" => true, "id" => "9" }, JSON.parse(out))
  end

  def test_a_refusal_prints_the_reason_and_the_fields
    stub_write(:post, "/contacts", status: 422, answer: { error: { code: "invalid", message: "Name can't be blank.", fields: { name: [ "can't be blank" ] } } })

    _, err, status = pd("contacts", "create", "kind=vendor")
    assert_equal 1, status
    assert_match(/Name can't be blank/, err)

    _, err, = pd("contacts", "create", "kind=vendor", "--json")
    assert_equal [ "can't be blank" ], JSON.parse(err).dig("error", "fields", "name")
  end

  def test_a_read_only_token_is_told_so
    stub_write(:post, "/contacts", status: 403, answer: { error: { code: "forbidden", message: "This token is read-only." } })
    _, err, status = pd("contacts", "create", "name=x")
    assert_equal 1, status
    assert_match(/read-only/, err)
  end

  def test_nothing_to_send_and_bad_pairs_and_bad_json_are_refused_before_asking
    assert_match(/field=value/, pd("contacts", "create")[1])
    assert_match(/field=value/, pd("contacts", "update", "9", "justaword")[1])
    assert_match(/JSON/, pd("contacts", "create", "--data", "{nope")[1])
    assert_match(/object/, pd("contacts", "create", "--data", "[1]")[1])
  end

  def test_only_what_the_api_writes_has_the_commands
    assert_match(/Could not find command/, pd("payments", "delete", "1")[1])     # not yet
    assert_match(/Could not find command/, pd("accounts", "delete", "1")[1])     # archived, never removed
    assert_match(/Could not find command/, pd("history", "create", "a=b")[1])
  end

  def test_describe_says_what_can_be_written_and_with_which_fields
    resources = JSON.parse(pd("describe").first)["resources"]
    contacts = resources.find { |r| r["name"] == "contacts" }
    assert_equal [ "pd contacts list", "pd contacts show ID", "pd contacts create field=value ...", "pd contacts update ID field=value ...", "pd contacts delete ID" ], contacts["commands"]
    assert_includes contacts["fields"], "tax_number"
    accounts = resources.find { |r| r["name"] == "accounts" }
    refute_includes accounts["commands"], "pd accounts delete ID"
    assert_includes accounts["fields"], "archived"
    assert_nil resources.find { |r| r["name"] == "history" }["fields"]
  end
end
