require "test_helper"

class BankingAndDescribeTest < CliTest
  def test_statement_lines_rules_and_recurring_invoices_are_resources
    configured!
    %w[bank-transactions bank-rules recurring-invoices].each do |name|
      path = "/" + name.tr("-", "_")
      stub_api(path, body: [])
      stub_api(path + "/5", body: { "id" => 5 })
      assert_equal 0, pd(name, "list").last, name
      assert_equal 0, pd(name, "show", "5").last, name
    end
  end

  def test_statement_lines_by_status_and_account
    configured!
    stub_api("/bank_transactions", query: { "status" => "unmatched", "bank_account_id" => "2", "q" => "acme" },
             body: [ { "id" => 7, "posted_on" => "2026-03-09", "payee" => "Acme", "description" => "ACH CREDIT", "amount" => "250.50", "status" => "unmatched", "document" => nil } ])
    out, _, status = pd("bank-transactions", "list", "--status", "unmatched", "--bank-account-id", "2", "--search", "acme")
    assert_equal 0, status
    assert_match(/7\s+2026-03-09\s+Acme\s+ACH CREDIT\s+250.50\s+unmatched\s+-/, out)
  end

  def test_reconciliation_is_one_table
    configured!
    stub_api("/reconciliation", body: [ { "bank_account_id" => 1, "name" => "Checking", "ledger_balance" => "-900.00", "statement_balance" => "-650.50",
                                          "difference" => "249.50", "unmatched_count" => 1, "unmatched_total" => "250.50" } ])
    out, _, status = pd("reconciliation")
    assert_equal 0, status
    assert_match(/Checking\s+-900.00\s+-650.50\s+249.50\s+1\s+250.50/, out)
  end

  def test_history_lists_and_narrows_and_has_no_show
    configured!
    stub_api("/history", query: { "kind" => "Contact", "from" => "2026-03-01" },
             body: [ { "id" => 3, "at" => "2026-03-05T09:00:00.000Z", "actor" => "Joel", "kind" => "Contacts", "subject_label" => "Acme", "action" => "updated", "summary" => "email changed" } ])
    out, _, status = pd("history", "list", "--kind", "Contact", "--from", "2026-03-01")
    assert_equal 0, status
    assert_match(/2026-03-05T09:00:00.000Z\s+Joel\s+Contacts\s+Acme\s+updated\s+email changed/, out)

    _, err, status = pd("history", "show", "3")
    assert_equal 1, status
    assert_match(/Could not find command/, err)
  end

  # ── describe: everything an agent may do, without asking the server ──

  def test_describe_is_json_and_needs_no_setting_up
    out, err, status = pd("describe")
    assert_equal [ 0, "" ], [ status, err ]
    described = JSON.parse(out)

    assert_equal PartitaDoppiaCli::VERSION, described["version"]
    assert_equal false, described["configured"]
    assert_match(/--json/, described["conventions"].join(" "))
  end

  def test_describe_names_every_resource_with_its_filters_and_fields
    resources = JSON.parse(pd("describe").first)["resources"]

    assert_equal PartitaDoppiaCli::RESOURCES.map(&:command), resources.map { |r| r["name"] }
    invoices = resources.find { |r| r["name"] == "invoices" }
    assert_equal [ "pd invoices list", "pd invoices show ID" ], invoices["commands"].first(2)
    assert_equal "draft, open, overdue, partial, paid, unpaid or voided", invoices["filters"]["--status"]
    assert_includes invoices["filters"].keys, "--updated-since"
    assert_includes invoices["filters"].keys, "--limit"
    assert_equal [ "pd history list" ], resources.find { |r| r["name"] == "history" }["commands"]
  end

  def test_describe_names_the_other_commands_and_how_reports_work
    described = JSON.parse(pd("describe").first)

    assert_equal %w[me organization reconciliation statements recodings recodings bank-statements], described["commands"].map { |c| c["name"] }
    reports = described["reports"]
    assert_equal [ "pd reports list", "pd reports show KEY", "pd reports saved ID" ], reports["commands"]
    assert_includes reports["settings"].keys, "--as-of"
    assert_includes reports["settings"].keys, "--set"
  end

  def test_describe_says_when_it_is_set_up
    configured!
    assert_equal true, JSON.parse(pd("describe").first)["configured"]
  end

  def test_every_described_command_exists
    described = JSON.parse(pd("describe").first)
    commands = described["resources"].flat_map { |r| r["commands"] } + described["commands"].map { |c| c["command"] } + described["reports"]["commands"]
    commands.each do |command|
      words = command.split.drop(1).reject { |w| w.match?(/\A[A-Z]+\z|=|\.\.\./) }
      out, err, = pd("help", *words)
      refute_match(/Could not find/, out + err, command)
    end
  end
end
