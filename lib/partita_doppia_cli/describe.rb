module PartitaDoppiaCli
  # `pd describe`: the whole tool as data, read from the same tables the
  # commands are built from, so it can't drift from them.
  class Describe
    CONVENTIONS = [
      "Pass --json to any command and read the JSON; without it the output is laid out for a person.",
      "A failure exits with status 1 and prints its reason to standard error (as JSON with --json).",
      "Money is a decimal string (\"900.00\"). Dates are YYYY-MM-DD, times ISO 8601.",
      "Ids are what other records point at (contact_id, account_id, bank_account_id).",
      "A list reads every page unless --limit stops it.",
      "For a total or a balance, run a report rather than adding up a list.",
      "A write needs a token made for writing (`pd me` shows its scope). Fields go as field=value; true, false and null are read as such, " \
      "anything else is text. A body with lists inside goes as --data '<json>' or --data - to read it from standard input.",
      "A refused write changes nothing; its reason, and the fields at fault, are in the error."
    ].freeze

    COMMANDS = {
      "me"             => "Who the token acts as, and whether it may write",
      "organization"   => "The organization: financial year end, lock date, control accounts, invoice numbering",
      "reconciliation" => "Each bank account's books beside its statement, and what is waiting to be matched",
      "statements send field=value ..." => "Email a customer their statement: contact_id, email, from, to, kind (activity or outstanding)",
      "recodings find" => "The lines on one account: --account-id, --from, --to, --customer-id, --vendor-id, --kind (invoices or costs)",
      "recodings apply field=value ..." => "Move found lines or flag them billable: account_id, line_keys (keys from find, with commas), to_account_id, bill_to",
      "bank-statements import FILE" => "Bring a statement in (CSV, OFX or QFX); --bank-account-id N unless an OFX file's account is known by its last four digits"
    }.freeze

    def initialize(configured:)
      @configured = configured
    end

    def to_h
      { "version" => VERSION, "configured" => @configured, "conventions" => CONVENTIONS,
        "commands" => COMMANDS.map { |name, about| { "name" => name.split.first, "command" => "pd #{name}", "about" => about } },
        "resources" => RESOURCES.map { |resource| resource_h(resource) },
        "reports" => reports_h }
    end

    private

    def resource_h(resource)
      filters = resource.flags.to_h { |flag, _, about| [ "--#{flag.tr('_', '-')}", about ] }
      { "name" => resource.command, "about" => resource.about, "commands" => resource.commands,
        "filters" => filters.merge("--limit" => "Stop after this many"), "columns" => resource.columns, "fields" => resource.fields,
        "actions" => resource.action_list.to_h.merge(Array(resource.collection_actions).to_h).compact.then { |actions| actions.empty? ? nil : actions },
        "lookups" => Array(resource.lookups).to_h { |name, about, _| [ name, about ] }.then { |lookups| lookups.empty? ? nil : lookups } }.compact
    end

    def reports_h
      { "about" => "Every financial report. `pd reports list --json` names each one, what it requires and the options it reads.",
        "commands" => [ "pd reports list", "pd reports show KEY", "pd reports saved ID" ],
        "settings" => Reports::SETTINGS.to_h { |name, about| [ "--#{name.tr('_', '-')}", about ] }
                                       .merge("--set" => "Any other option the report lists, as name=value (compare_count=2 detail=1)"),
        "answer" => "title, subtitle, options (what it ran with), columns, and rows of kind section/row/subtotal/total/note whose cells line up with the columns" }
    end
  end
end
