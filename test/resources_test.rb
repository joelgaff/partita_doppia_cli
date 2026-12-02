require "test_helper"

# Every list in the API is reached the same way: `pd <resource> list` and `pd <resource> show ID`.
class ResourcesTest < CliTest
  def setup
    super
    configured!
  end

  CONTACTS = [ { "id" => 1, "name" => "Acme Widgets", "kind" => "customer", "email" => "billing@acme.example", "phone" => nil },
               { "id" => 2, "name" => "Hetzner", "kind" => "vendor", "email" => nil, "phone" => nil } ].freeze

  def test_list_prints_a_table_of_the_columns_that_matter
    stub_api("/contacts", body: CONTACTS)

    out, _, status = pd("contacts", "list")

    assert_equal 0, status
    lines = out.lines.map(&:rstrip)
    assert_match(/\AID\s+NAME\s+KIND\s+EMAIL/, lines[0])
    assert_match(/\A1\s+Acme Widgets\s+customer\s+billing@acme.example/, lines[1])
    assert_match(/\A2\s+Hetzner\s+vendor\s+-/, lines[2])
  end

  def test_list_as_json_is_every_record_in_full
    stub_api("/contacts", body: CONTACTS)
    out, = pd("contacts", "list", "--json")
    assert_equal CONTACTS, JSON.parse(out)
  end

  def test_list_passes_its_filters_on
    stub_api("/contacts", query: { "kind" => "vendor", "q" => "hetz", "updated_since" => "2026-05-01T00:00:00Z" }, body: [ CONTACTS.last ])
    out, _, status = pd("contacts", "list", "--kind", "vendor", "--search", "hetz", "--updated-since", "2026-05-01T00:00:00Z", "--json")
    assert_equal 0, status
    assert_equal [ "Hetzner" ], JSON.parse(out).map { |c| c["name"] }
  end

  def test_list_follows_every_page_unless_limited
    stub_api("/contacts", body: [ CONTACTS.first ], headers: { "Link" => %(<#{URL}/api/v1/contacts?page=2>; rel="next") })
    stub_api("/contacts", query: { "page" => "2" }, body: [ CONTACTS.last ])

    out, = pd("contacts", "list", "--json")
    assert_equal 2, JSON.parse(out).size

    out, = pd("contacts", "list", "--limit", "1", "--json")
    assert_equal 1, JSON.parse(out).size
  end

  def test_show_prints_one_record
    stub_api("/contacts/1", body: CONTACTS.first)
    out, _, status = pd("contacts", "show", "1")
    assert_equal 0, status
    assert_match(/^name\s+Acme Widgets$/, out)
    assert_match(/^phone\s+-$/, out)
  end

  def test_show_of_something_missing_fails_with_the_api_s_reason
    stub_api("/contacts/99", status: 404, body: { error: { code: "not_found", message: "No such record." } })
    _, err, status = pd("contacts", "show", "99")
    assert_equal 1, status
    assert_match(/No such record/, err)
  end

  def test_a_filter_the_api_refuses_fails_the_same_way
    stub_api("/accounts", query: { "type" => "imaginary" }, status: 400, body: { error: { code: "invalid_parameter", message: "type must be one of: asset." } })
    _, err, status = pd("accounts", "list", "--type", "imaginary")
    assert_equal 1, status
    assert_match(/type must be one of/, err)
  end

  def test_every_reference_resource_has_list_and_show
    %w[accounts contacts tax-rates tracking-categories bank-accounts].each do |name|
      path = "/" + name.tr("-", "_")
      stub_api(path, body: [])
      stub_api(path + "/5", body: { "id" => 5 })
      assert_equal [ "Nothing.\n", 0 ], pd(name, "list").values_at(0, 2), name
      assert_equal 0, pd(name, "show", "5").last, name
    end
  end

  def test_help_names_the_resources
    out, = pd("help")
    %w[accounts contacts tax-rates tracking-categories bank-accounts].each { |name| assert_match(/pd #{name}/, out) }
  end
end
