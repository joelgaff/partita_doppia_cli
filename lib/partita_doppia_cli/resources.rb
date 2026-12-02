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
                 columns: %w[id code name kind institution last_four statement_balance archived])
  ].freeze
end
