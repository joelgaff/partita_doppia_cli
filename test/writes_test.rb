require "test_helper"

# Writing: `pd <resource> create field=value ...`, `update ID field=value ...`, `delete ID`.
class WritesTest < CliTest
  def setup
    super
    configured!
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
    assert_match(/Could not find command/, pd("saved-reports", "delete", "1")[1])   # made and removed in the web app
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

# Documents and payments: the same commands, plus lines, approve and void.
class DocumentWritesTest < CliTest
  def setup
    super
    configured!
  end

  def test_a_document_s_lines_go_one_a_flag
    body = { "contact_id" => "4", "date" => "2026-06-01", "approve" => true,
             "lines" => [ { "description" => "Consulting work", "quantity" => "2", "unit_amount" => "500", "account_id" => "12" },
                          { "description" => "Travel", "unit_amount" => "80", "account_id" => "12", "tracking_option_ids" => [ "3", "7" ] } ] }
    stub_write(:post, "/invoices", body: body, status: 201, answer: { "id" => 9, "number" => "INV-0009", "status" => "open", "total" => "1080.00" })

    out, _, status = pd("invoices", "create", "contact_id=4", "date=2026-06-01", "approve=true",
                        "--line", "description='Consulting work' quantity=2 unit_amount=500 account_id=12",
                        "--line", "description=Travel unit_amount=80 account_id=12 tracking_option_ids=3,7")
    assert_equal 0, status
    assert_match(/^number\s+INV-0009$/, out)
  end

  def test_lines_on_an_update_and_a_line_that_is_not_pairs_is_refused
    stub_write(:patch, "/invoices/9", body: { "lines" => [ { "id" => "31", "unit_amount" => "600" } ] }, answer: { "id" => 9 })
    assert_equal 0, pd("invoices", "update", "9", "--line", "id=31 unit_amount=600").last
    assert_match(/field=value/, pd("invoices", "update", "9", "--line", "just words")[1])
  end

  def test_approve_and_void_are_commands_of_their_own
    stub_write(:post, "/invoices/9/approve", answer: { "id" => 9, "state" => "approved" })
    stub_write(:post, "/bills/4/void", answer: { "id" => 4, "status" => "voided" })
    assert_match(/^state\s+approved$/, pd("invoices", "approve", "9").first)
    assert_match(/^status\s+voided$/, pd("bills", "void", "4").first)
    assert_match(/Could not find command/, pd("contacts", "void", "1")[1])
    assert_match(/Could not find command/, pd("expenses", "approve", "1")[1])
  end

  def test_every_kind_of_document_can_be_made_changed_voided_and_deleted
    %w[invoices bills expenses deposits transfers journal-entries].each do |name|
      path = "/" + name.tr("-", "_")
      stub_write(:post, path, status: 201, answer: { "id" => 1 })
      stub_write(:patch, path + "/1", answer: { "id" => 1 })
      stub_write(:post, path + "/1/void", answer: { "id" => 1 })
      stub_write(:delete, path + "/1", status: 204, answer: nil)
      assert_equal [ 0, 0, 0, 0 ], [ pd(name, "create", "memo=x"), pd(name, "update", "1", "memo=y"), pd(name, "void", "1"), pd(name, "delete", "1") ].map(&:last), name
    end
  end

  def test_a_payment_is_recorded_and_removed_never_changed
    stub_write(:post, "/payments", body: { "document_id" => "9", "amount" => "400", "paid_on" => "2026-06-10" }, status: 201, answer: { "id" => 2, "amount" => "400.00" })
    stub_write(:delete, "/payments/2", status: 204, answer: nil)
    assert_equal 0, pd("payments", "create", "document_id=9", "amount=400", "paid_on=2026-06-10").last
    assert_equal 0, pd("payments", "delete", "2").last
    assert_equal 1, pd("payments", "update", "2", "amount=1").last   # no such command, and nothing is sent
  end

  def test_an_idempotency_key_goes_as_a_header
    stub = stub_request(:post, URL + "/api/v1/invoices").with(headers: { "Idempotency-Key" => "run-42" })
                                                        .to_return(status: 201, body: '{"id":9}', headers: { "Content-Type" => "application/json" })
    assert_equal 0, pd("invoices", "create", "memo=x", "--idempotency-key", "run-42").last
    assert_requested stub
  end

  def test_describe_lists_the_document_commands_and_fields
    invoices = JSON.parse(pd("describe").first)["resources"].find { |r| r["name"] == "invoices" }
    assert_includes invoices["commands"], "pd invoices approve ID"
    assert_includes invoices["commands"], "pd invoices void ID"
    assert_includes invoices["fields"].join(" "), "lines"
    assert_match(/approve \(true/, invoices["fields"].join(" "))
  end
end

# Reconciling: a statement in, then each line matched, coded, moved or set aside.
class BankingWritesTest < CliTest
  def setup
    super
    configured!
  end

  def test_a_statement_file_is_read_and_sent_with_its_name
    path = File.join(@config_home, "june.csv")
    File.write(path, "Date,Amount\n2026-06-11,-40\n")
    stub_write(:post, "/bank_statements", body: { "content" => "Date,Amount\n2026-06-11,-40\n", "filename" => "june.csv", "bank_account_id" => "2" },
               status: 201, answer: { "bank_account_id" => 2, "imported" => 1, "duplicates" => 0, "errors" => [] })

    out, _, status = pd("bank-statements", "import", path, "--bank-account-id", "2")
    assert_equal 0, status
    assert_match(/^imported\s+1$/, out)
  end

  def test_a_statement_file_that_is_not_there_is_said_before_asking
    _, err, status = pd("bank-statements", "import", "/no/such/file.ofx")
    assert_equal 1, status
    assert_match(/No such file/, err)
  end

  def test_a_line_is_matched_coded_moved_set_aside_and_undone
    { [ "match", "7", "document_id=9", "amount=100" ]                       => { "document_id" => "9", "amount" => "100" },
      [ "categorize", "7", "account_id=40", "contact_name=Landlord" ]      => { "account_id" => "40", "contact_name" => "Landlord" },
      [ "transfer", "7", "other_bank_account_id=3" ]                       => { "other_bank_account_id" => "3" } }.each do |args, body|
      stub_write(:post, "/bank_transactions/7/#{args.first}", body: body, answer: { "id" => 7, "status" => "matched" })
      out, _, status = pd("bank-transactions", *args)
      assert_equal 0, status, args.first
      assert_match(/^status\s+matched$/, out)
    end

    %w[ignore unmatch].each do |action|
      stub = stub_request(:post, URL + "/api/v1/bank_transactions/7/#{action}").with { |request| request.body.to_s.empty? }
                                                                                .to_return(status: 200, body: '{"id":7}', headers: { "Content-Type" => "application/json" })
      assert_equal 0, pd("bank-transactions", action, "7").last, action
      assert_requested stub
    end
  end

  def test_allocate_takes_its_split_as_data
    body = { "allocations" => [ { "document_id" => 9, "amount" => "250" } ], "remainder" => { "account_id" => 12, "contact_name" => "Acme" } }
    stub_write(:post, "/bank_transactions/7/allocate", body: body, answer: { "id" => 7 })
    assert_equal 0, pd("bank-transactions", "allocate", "7", "--data", JSON.generate(body)).last
  end

  def test_bank_rules_are_written_and_run
    stub_write(:post, "/bank_rules", status: 201, answer: { "id" => 1 })
    stub_write(:delete, "/bank_rules/1", status: 204, answer: nil)
    stub_write(:post, "/bank_rules/apply", answer: { "applied" => 2, "suggested" => 1 })
    assert_equal 0, pd("bank-rules", "create", "--data", '{"name":"Rent","action_kind":"Expense","conditions":[{"field":"payee","operator":"contains","value":"landlord"}]}').last
    assert_equal 0, pd("bank-rules", "delete", "1").last
    out, _, status = pd("bank-rules", "apply")
    assert_equal 0, status
    assert_match(/^applied\s+2$/, out)
  end

  def test_describe_knows_the_reconcile_commands
    described = JSON.parse(pd("describe").first)
    lines = described["resources"].find { |r| r["name"] == "bank-transactions" }
    %w[match allocate categorize transfer ignore unmatch].each { |action| assert_includes lines["commands"].join("\n"), "pd bank-transactions #{action} ID" }
    assert_includes described["resources"].find { |r| r["name"] == "bank-rules" }["commands"], "pd bank-rules apply"
    assert_includes described["commands"].map { |c| c["command"] }, "pd bank-statements import FILE"
  end
end

# The rest: recurring invoices, budgets, sending, find and recode.
class RestWritesTest < CliTest
  def setup
    super
    configured!
  end

  def test_recurring_invoices_and_budgets_are_written_like_anything_else
    %w[recurring-invoices budgets].each do |name|
      path = "/" + name.tr("-", "_")
      stub_write(:post, path, status: 201, answer: { "id" => 1 })
      stub_write(:patch, path + "/1", answer: { "id" => 1 })
      stub_write(:delete, path + "/1", status: 204, answer: nil)
      assert_equal [ 0, 0, 0 ], [ pd(name, "create", "name=x"), pd(name, "update", "1", "name=y"), pd(name, "delete", "1") ].map(&:last), name
    end
    stub_write(:post, "/recurring_invoices/1/run", status: 201, answer: { "id" => 9, "type" => "invoice" })
    assert_match(/^type\s+invoice$/, pd("recurring-invoices", "run", "1").first)
  end

  def test_an_invoice_is_emailed_and_marked
    stub_write(:post, "/invoices/9/send_email", body: { "to" => "billing@acme.example", "subject" => "Your invoice" }, answer: { "id" => 9, "sent_at" => "2026-06-15T00:00:00Z" })
    stub_write(:post, "/invoices/9/mark_sent", answer: { "id" => 9 })
    stub_write(:post, "/invoices/9/mark_unsent", answer: { "id" => 9 })
    assert_equal 0, pd("invoices", "send-email", "9", "to=billing@acme.example", "subject=Your invoice").last
    assert_equal 0, pd("invoices", "mark-sent", "9").last
    assert_equal 0, pd("invoices", "mark-unsent", "9").last
  end

  def test_a_statement_is_sent
    stub_write(:post, "/statements", body: { "contact_id" => "4", "email" => "billing@acme.example", "kind" => "outstanding" }, status: 201, answer: { "contact_id" => 4 })
    assert_equal 0, pd("statements", "send", "contact_id=4", "email=billing@acme.example", "kind=outstanding").last
  end

  def test_lines_are_found_and_then_recoded
    stub_api("/recodings", query: { "account_id" => "40", "from" => "2026-05-01" },
             body: { "account_id" => 40, "total" => "900.00", "lines" => [ { "key" => "line_item_7", "document" => { "type" => "expense", "id" => 3 }, "date" => "2026-05-01", "amount" => "900.00" } ] })
    out, _, status = pd("recodings", "find", "--account-id", "40", "--from", "2026-05-01")
    assert_equal 0, status
    assert_match(/line_item_7\s+expense 3\s+2026-05-01/, out)

    stub_write(:post, "/recodings", body: { "account_id" => "40", "to_account_id" => "41", "line_keys" => [ "line_item_7", "line_item_8" ] }, status: 201, answer: { "moved" => 2 })
    out, _, status = pd("recodings", "apply", "account_id=40", "to_account_id=41", "line_keys=line_item_7,line_item_8")
    assert_equal 0, status
    assert_match(/^moved\s+2$/, out)
  end

  def test_describe_has_them
    described = JSON.parse(pd("describe").first)
    commands = described["commands"].map { |c| c["command"] }
    assert_includes commands, "pd statements send field=value ..."
    assert_includes commands, "pd recodings find"
    assert_includes commands, "pd recodings apply field=value ..."
    invoices = described["resources"].find { |r| r["name"] == "invoices" }
    assert_includes invoices["commands"], "pd invoices send-email ID field=value ..."
  end
end
