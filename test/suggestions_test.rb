require "test_helper"

# What the app would do with a statement line, and taking it up on it.
class SuggestionsTest < CliTest
  SUGGESTIONS = [
    { "kind" => "rule", "score" => 100, "label" => "Rule “Rent”: Expense to 400 Rent", "confident" => true, "target" => { "type" => "bank_rule", "id" => 3 },
      "coding" => { "account_id" => 40, "contact_name" => "Landlord LLC", "accounts" => [ "400 Rent" ], "tracking" => [] } },
    { "kind" => "memory", "score" => 30, "label" => "Expense · Landlord LLC", "confident" => false, "target" => nil, "count" => 1,
      "coding" => { "account_id" => 41, "contact_name" => "Landlord LLC", "accounts" => [ "410 Hosting" ], "tracking" => [ "North" ] } }
  ].freeze

  def test_a_lines_suggestions_are_a_table_best_first
    configured!
    stub_api("/bank_transactions/72/suggestions", body: SUGGESTIONS)
    out, _, status = pd("bank-transactions", "suggestions", "72")

    assert_equal 0, status
    assert_match(/KIND\s+CONFIDENT\s+TARGET\s+LABEL\s+CODING/, out)
    assert_match(/rule\s+yes\s+bank_rule 3\s+Rule “Rent”: Expense to 400 Rent\s+400 Rent · Landlord LLC/, out)
    assert_match(/memory\s+no\s+-\s+Expense · Landlord LLC\s+410 Hosting · North · Landlord LLC/, out)
  end

  def test_suggestions_as_json_are_what_the_api_sent
    configured!
    stub_api("/bank_transactions/72/suggestions", body: SUGGESTIONS)
    out, _, status = pd("bank-transactions", "suggestions", "72", "--json")
    assert_equal [ 0, SUGGESTIONS ], [ status, JSON.parse(out) ]
  end

  def test_a_line_with_none_says_so
    configured!
    stub_api("/bank_transactions/72/suggestions", body: [])
    assert_match(/Nothing/, pd("bank-transactions", "suggestions", "72").first)
  end

  def test_the_waiting_list_shows_each_lines_best_suggestion
    configured!
    stub_api("/bank_transactions", query: { "status" => "unmatched" },
             body: [ { "id" => 72, "posted_on" => "2026-06-10", "payee" => "LANDLORD", "description" => "ACH", "amount" => "-900.00", "status" => "unmatched", "document" => nil, "suggestion" => SUGGESTIONS.first },
                     { "id" => 73, "posted_on" => "2026-06-10", "payee" => "HOST", "description" => "CARD", "amount" => "-48.00", "status" => "unmatched", "document" => nil, "suggestion" => SUGGESTIONS.last },
                     { "id" => 74, "posted_on" => "2026-06-09", "payee" => "MYSTERY", "description" => "CARD", "amount" => "-7.00", "status" => "unmatched", "document" => nil, "suggestion" => nil } ])
    out, = pd("bank-transactions", "list", "--status", "unmatched")

    assert_match(/72 .*unmatched\s+-\s+sure: rule 3, Rule “Rent”: Expense to 400 Rent$/, out)
    assert_match(/73 .*unmatched\s+-\s+maybe: memory, Expense · Landlord LLC$/, out)
    assert_match(/74 .*unmatched\s+-\s+-$/, out)
  end

  def test_accepting_one_names_its_kind_and_target
    configured!
    stub_write(:post, "/bank_transactions/72/accept_suggestion", body: { "kind" => "rule", "target_id" => "3", "billable_to" => "Northwind" },
               answer: { "id" => 72, "status" => "matched", "document" => { "type" => "expense", "id" => 9 } })
    out, _, status = pd("bank-transactions", "accept-suggestion", "72", "kind=rule", "target_id=3", "billable_to=Northwind")

    assert_equal 0, status
    assert_match(/status\s+matched/, out)
    assert_match(/type\s+expense/, out)
  end

  def test_one_that_is_not_sure_is_refused_in_the_apps_words
    configured!
    stub_write(:post, "/bank_transactions/73/accept_suggestion", status: 422,
               answer: { error: { code: "invalid", message: "That is not a confident suggestion for this line; use match or categorize." } })
    _, err, status = pd("bank-transactions", "accept-suggestion", "73", "kind=memory")
    assert_equal 1, status
    assert_match(/not a confident suggestion/, err)
  end

  def test_describe_names_both
    commands = JSON.parse(pd("describe").first)["resources"].find { |r| r["name"] == "bank-transactions" }
    assert_includes commands["commands"], "pd bank-transactions suggestions ID"
    assert_includes commands["commands"], "pd bank-transactions accept-suggestion ID field=value ..."
    assert_includes commands["columns"], "suggestion"
    assert_match(/confident/, commands["actions"]["accept_suggestion"])
    assert_match(/would do/, commands["lookups"]["suggestions"])
  end
end
