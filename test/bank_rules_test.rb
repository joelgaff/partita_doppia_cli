require "test_helper"

# A rule's fields, as the table names them.
class BankRulesTest < Minitest::Test
  def test_a_rule_takes_the_customer_its_expenses_are_billed_to
    rules = PartitaDoppiaCli::RESOURCES.find { |r| r.name == "bank_rules" }
    assert_includes rules.fields, "billable_to_id"
  end
end
