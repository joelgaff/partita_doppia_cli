module PartitaDoppiaCli
  # Every list the API serves: what it is, the filters its list takes and the
  # columns a person is shown. `--json` always carries every field.
  Resource = Struct.new(:name, :about, :filters, :columns, keyword_init: true) do
    def path    = "/#{name}"
    def command = name.tr("_", "-")

    # Each filter as [command-line flag, API parameter, what it does]. The API's `q` is `--search` here.
    def flags = COMMON_FILTERS.merge(filters).map { |param, about| [ param == "q" ? "search" : param, param, about ] }
  end

  COMMON_FILTERS = {
    "updated_since" => "Only what changed at or after this time (2026-05-01T00:00:00Z)"
  }.freeze

  DOCUMENT_FILTERS = {
    "from" => "Dated on or after this date (2026-05-01)", "to" => "Dated on or before this date", "contact_id" => "With this contact"
  }.freeze

  RESOURCES = [
    Resource.new(name: "accounts", about: "The chart of accounts",
                 filters: { "type" => "asset, liability, equity, revenue or expense", "archived" => "true or false; both when left out",
                            "q" => "Search name, code and description" },
                 columns: %w[id code name type report_section archived]),
    Resource.new(name: "contacts", about: "Customers and vendors",
                 filters: { "kind" => "customer or vendor", "q" => "Search name, email and phone" },
                 columns: %w[id name kind email phone]),
    Resource.new(name: "tax_rates", about: "Tax rates", filters: {}, columns: %w[id name rate xero_tax_type]),
    Resource.new(name: "tracking_categories", about: "Tracking categories and their options", filters: {}, columns: %w[id name active options]),
    Resource.new(name: "bank_accounts", about: "Bank accounts and cards",
                 filters: { "archived" => "true or false; both when left out" },
                 columns: %w[id code name kind institution last_four statement_balance archived]),
    Resource.new(name: "invoices", about: "Sales invoices",
                 filters: DOCUMENT_FILTERS.merge("status" => "draft, open, overdue, partial, paid, unpaid or voided", "number" => "The invoice's number, exactly"),
                 columns: %w[id number date due_date name status total balance_due]),
    Resource.new(name: "bills", about: "Bills to pay",
                 filters: DOCUMENT_FILTERS.merge("status" => "draft, open, partial, paid, unpaid or voided", "number" => "The bill's number, exactly"),
                 columns: %w[id number date due_date name status total balance_due]),
    Resource.new(name: "expenses", about: "Money spent straight from a bank account",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided", "bank_account_id" => "Paid from this bank account"),
                 columns: %w[id date name memo total status]),
    Resource.new(name: "deposits", about: "Money received straight into a bank account",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided", "bank_account_id" => "Paid into this bank account"),
                 columns: %w[id date name memo total status]),
    Resource.new(name: "transfers", about: "Money moved between bank accounts",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided"),
                 columns: %w[id date from_bank_account_id to_bank_account_id total status]),
    Resource.new(name: "journal_entries", about: "Manual journals",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided"),
                 columns: %w[id date narrative total cash_basis status]),
    Resource.new(name: "payments", about: "Payments on invoices and bills",
                 filters: { "document_id" => "On this invoice or bill", "bank_account_id" => "Through this bank account",
                            "from" => "Paid on or after this date (2026-05-01)", "to" => "Paid on or before this date" },
                 columns: %w[id paid_on document_type document_id direction amount bank_account_id reference]),
    Resource.new(name: "budgets", about: "Budgets; show one for its figures by account and month", filters: {},
                 columns: %w[id name tracking_option_id first_month last_month]),
    Resource.new(name: "saved_reports", about: "Reports saved under a name (run one with `pd reports saved ID`)", filters: {},
                 columns: %w[id name report_type favorite options])
  ].freeze
end
