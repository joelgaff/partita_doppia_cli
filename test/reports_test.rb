require "test_helper"

class ReportsTest < CliTest
  def setup
    super
    configured!
  end

  TRIAL_BALANCE = {
    "key" => "trial_balance", "title" => "Trial balance", "subtitle" => "As at Mar 31, 2026", "options" => { "to" => "2026-03-31" },
    "columns" => [ { "label" => "Code", "type" => "text" }, { "label" => "Account", "type" => "text" }, { "label" => "Debit", "type" => "money" }, { "label" => "Credit", "type" => "money" } ],
    "rows" => [ { "kind" => "section", "cells" => [ "Assets", nil, nil, nil ] },
                { "kind" => "row", "cells" => [ "120", "AR", "850.00", nil ], "account_id" => 3 },
                { "kind" => "row", "cells" => [ "200", "Sales", nil, "1250.00" ], "account_id" => 4 },
                { "kind" => "total", "cells" => [ nil, "Totals", "1330.00", "1330.00" ] } ]
  }.freeze

  def test_list_is_the_catalogue
    stub_api("/reports", body: [ { "key" => "profit_and_loss", "title" => "Profit and loss", "description" => "Income less expenses.", "requires" => nil, "options" => %w[from to basis] },
                                 { "key" => "account_summary", "title" => "Account summary", "description" => "One account.", "requires" => "account_id", "options" => %w[from to] } ])
    out, _, status = pd("reports", "list")

    assert_equal 0, status
    assert_match(/KEY\s+TITLE\s+REQUIRES\s+OPTIONS/, out.lines.first)
    assert_match(/account_summary\s+Account summary\s+account_id\s+from, to/, out)
  end

  def test_show_prints_the_title_the_period_and_the_table_with_money_to_the_right
    stub_api("/reports/trial_balance", query: { "as_of" => "2026-03-31" }, body: TRIAL_BALANCE)

    out, _, status = pd("reports", "show", "trial_balance", "--as-of", "2026-03-31")

    assert_equal 0, status
    lines = out.lines.map(&:chomp)
    assert_equal [ "Trial balance", "As at Mar 31, 2026", "" ], lines.first(3)
    assert_match(/\ACODE\s+ACCOUNT\s+DEBIT\s+CREDIT\z/, lines[3])
    assert_equal "Assets", lines[4]
    assert_match(/\A120\s+AR\s+850.00\s*\z/, lines[5])
    assert_match(/\A\s+Totals\s+1330.00\s+1330.00\z/, lines[7])
    assert_equal lines[5].index("850.00") + 6, lines[7].index("1330.00") + 7, "amounts line up on the right"
  end

  def test_show_passes_the_common_settings_and_anything_else_by_name
    stub_api("/reports/profit_and_loss", query: { "from" => "2026-03-01", "to" => "2026-03-31", "basis" => "cash", "compare_count" => "2", "show_codes" => "0" },
             body: TRIAL_BALANCE.merge("key" => "profit_and_loss"))

    _, err, status = pd("reports", "show", "profit_and_loss", "--from", "2026-03-01", "--to", "2026-03-31", "--basis", "cash",
                        "--set", "compare_count=2", "show_codes=0", "--json")
    assert_equal [ 0, "" ], [ status, err ]
  end

  def test_show_takes_what_the_report_is_about
    stub_api("/reports/account_summary", query: { "account_id" => "3", "preset" => "last_month" }, body: TRIAL_BALANCE)
    assert_equal 0, pd("reports", "show", "account_summary", "--account-id", "3", "--preset", "last_month").last
  end

  def test_show_as_json_is_the_report_as_sent
    stub_api("/reports/trial_balance", body: TRIAL_BALANCE)
    out, = pd("reports", "show", "trial_balance", "--json")
    assert_equal TRIAL_BALANCE, JSON.parse(out)
  end

  def test_a_report_that_is_not_a_table_prints_as_a_record
    stub_api("/reports/cash_projection", query: { "days" => "7" },
             body: { "key" => "cash_projection", "title" => "Cash projection", "days" => 7, "ending_balance" => "1170.00", "items" => [] })
    out, _, status = pd("reports", "show", "cash_projection", "--set", "days=7")
    assert_equal 0, status
    assert_match(/^ending balance\s+1170.00$/, out)
  end

  def test_a_refused_report_fails_with_the_reason
    stub_api("/reports/account_summary", status: 400, body: { error: { code: "invalid_parameter", message: "account_id is required for this report." } })
    _, err, status = pd("reports", "show", "account_summary")
    assert_equal 1, status
    assert_match(/account_id is required/, err)
  end

  def test_a_setting_without_a_value_is_refused_before_asking
    _, err, status = pd("reports", "show", "trial_balance", "--set", "basis")
    assert_equal 1, status
    assert_match(/name=value/, err)
  end

  def test_saved_runs_a_saved_report
    stub_api("/saved_reports/4/report", body: TRIAL_BALANCE.merge("title" => "March on cash", "saved_report_id" => 4))
    out, _, status = pd("reports", "saved", "4")
    assert_equal 0, status
    assert_equal "March on cash", out.lines.first.chomp
  end

  def test_budgets_and_saved_reports_are_resources_too
    %w[budgets saved-reports].each do |name|
      stub_api("/" + name.tr("-", "_"), body: [])
      assert_equal 0, pd(name, "list").last, name
    end
  end
end
