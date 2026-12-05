module PartitaDoppiaCli
  # Every list the API serves: what it is, the filters its list takes and the
  # columns a person is shown. `--json` always carries every field.
  # `writes` says which of create, update and delete the API takes for it, and
  # `fields` what a create or update may send.
  # `actions` are things done to one record (`pd invoices void 9`), with what each takes;
  # `collection_actions` are done to the lot (`pd bank-rules apply`).
  # `lookups` read a list that belongs to one record (`pd bank-transactions suggestions 72`): name, what it is, columns.
  Resource = Struct.new(:name, :about, :filters, :columns, :list_only, :writes, :fields, :actions, :collection_actions, :lookups, keyword_init: true) do
    def path    = "/#{name}"
    def command = name.tr("_", "-")
    def writes?(verb) = Array(writes).include?(verb)

    def commands
      [ "pd #{command} list", ("pd #{command} show ID" unless list_only),
        ("pd #{command} create field=value ..." if writes?(:create)), ("pd #{command} update ID field=value ..." if writes?(:update)),
        ("pd #{command} delete ID" if writes?(:delete)),
        *Array(lookups).map { |lookup, _| "pd #{command} #{lookup.tr('_', '-')} ID" },
        *action_list.map { |action, takes| "pd #{command} #{action.tr('_', '-')} ID#{' field=value ...' if takes}" },
        *Array(collection_actions).to_h.keys.map { |action| "pd #{command} #{action}" } ].compact
    end

    # [ name, what it takes or nil ] for each action; a bare name takes nothing.
    def action_list = Array(actions).map { |action| action.is_a?(Array) ? action : [ action, nil ] }

    # Each filter as [command-line flag, API parameter, what it does]. The API's `q` is `--search` here.
    def flags = COMMON_FILTERS.merge(filters).map { |param, about| [ param == "q" ? "search" : param, param, about ] }
  end

  COMMON_FILTERS = {
    "updated_since" => "Only what changed at or after this time (2026-05-01T00:00:00Z)"
  }.freeze

  DOCUMENT_FILTERS = {
    "from" => "Dated on or after this date (2026-05-01)", "to" => "Dated on or before this date", "contact_id" => "With this contact"
  }.freeze

  LINES = "lines (each: id, description, quantity, unit_amount, account_id, tax_rate_id, tracking_option_ids, rebills_document_id; one --line a line, or --data)".freeze
  DOCUMENT_FIELDS = %w[contact_id contact_name date reference memo].freeze
  ALL = %i[create update delete].freeze

  RESOURCES = [
    Resource.new(name: "accounts", about: "The chart of accounts",
                 filters: { "type" => "asset, liability, equity, revenue or expense", "archived" => "true or false; both when left out",
                            "q" => "Search name, code and description" },
                 columns: %w[id code name type report_section archived], writes: %i[create update],
                 fields: %w[type name code description report_section billing_income_account_id archived]),
    Resource.new(name: "contacts", about: "Customers and vendors",
                 filters: { "kind" => "customer or vendor", "q" => "Search name, email and phone" },
                 columns: %w[id name kind email phone], writes: %i[create update delete],
                 fields: %w[name kind email phone first_name last_name account_number tax_number address city region postal_code country notes]),
    Resource.new(name: "tax_rates", about: "Tax rates", filters: {}, columns: %w[id name rate xero_tax_type], writes: %i[create update delete],
                 fields: %w[name rate xero_tax_type liability_account_id asset_account_id]),
    Resource.new(name: "tracking_categories", about: "Tracking categories and their options", filters: {}, columns: %w[id name active options],
                 writes: %i[create update delete], fields: [ "name", "active", "options (a list of {id, name, active, position, _destroy}; use --data)" ]),
    Resource.new(name: "bank_accounts", about: "Bank accounts and cards",
                 filters: { "archived" => "true or false; both when left out" },
                 columns: %w[id code name kind institution last_four statement_balance archived], writes: %i[create update],
                 fields: %w[name code kind institution last_four description archived]),
    Resource.new(name: "invoices", about: "Sales invoices",
                 filters: DOCUMENT_FILTERS.merge("status" => "draft, open, overdue, partial, paid, unpaid or voided", "number" => "The invoice's number, exactly"),
                 columns: %w[id number date due_date name status total balance_due], writes: ALL,
                 actions: [ "approve", "void", [ "send_email", "to (an address, or several with commas), subject, body, copy_to: emails it with the PDF and marks it sent" ],
                            "mark_sent", "mark_unsent" ],
                 fields: DOCUMENT_FIELDS + [ "number", "due_date", "approve (true to approve as it is saved; a new invoice is a draft otherwise)", LINES ]),
    Resource.new(name: "bills", about: "Bills to pay",
                 filters: DOCUMENT_FILTERS.merge("status" => "draft, open, partial, paid, unpaid or voided", "number" => "The bill's number, exactly"),
                 columns: %w[id number date due_date name status total balance_due], writes: ALL, actions: %w[approve void],
                 fields: DOCUMENT_FIELDS + [ "number", "due_date", "billable_to_id", "approve (true to approve as it is saved; a new bill is a draft otherwise)", LINES ]),
    Resource.new(name: "expenses", about: "Money spent straight from a bank account",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided", "bank_account_id" => "Paid from this bank account"),
                 columns: %w[id date name memo total status], writes: ALL, actions: %w[void],
                 fields: DOCUMENT_FIELDS + [ "bank_account_id (the usual one when left out)", "billable_to_id", LINES ]),
    Resource.new(name: "deposits", about: "Money received straight into a bank account",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided", "bank_account_id" => "Paid into this bank account"),
                 columns: %w[id date name memo total status], writes: ALL, actions: %w[void],
                 fields: DOCUMENT_FIELDS + [ "bank_account_id (the usual one when left out)", LINES ]),
    Resource.new(name: "transfers", about: "Money moved between bank accounts",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided"),
                 columns: %w[id date from_bank_account_id to_bank_account_id total status], writes: ALL, actions: %w[void],
                 fields: %w[date reference memo total from_bank_account_id to_bank_account_id]),
    Resource.new(name: "journal_entries", about: "Manual journals",
                 filters: DOCUMENT_FILTERS.merge("status" => "voided"),
                 columns: %w[id date narrative total cash_basis status], writes: ALL, actions: %w[void],
                 fields: %w[date reference memo narrative cash_basis] + [ "lines (each: id, account_id, debit, credit, memo, tracking_option_ids; debits must equal credits)" ]),
    Resource.new(name: "payments", about: "Payments on invoices and bills",
                 filters: { "document_id" => "On this invoice or bill", "bank_account_id" => "Through this bank account",
                            "from" => "Paid on or after this date (2026-05-01)", "to" => "Paid on or before this date" },
                 columns: %w[id paid_on document_type document_id direction amount bank_account_id reference], writes: %i[create delete],
                 fields: [ "document_id (the invoice or bill)", "amount", "paid_on (today when left out)", "bank_account_id (the usual one when left out)", "reference", "memo" ]),
    Resource.new(name: "bank_transactions", about: "Statement lines as the bank sent them, with what each was matched to and, while waiting, the app's best suggestion",
                 filters: { "status" => "unmatched, matched or ignored", "bank_account_id" => "On this bank account",
                            "from" => "Posted on or after this date (2026-05-01)", "to" => "Posted on or before this date", "q" => "Search payee, description and reference" },
                 columns: %w[id posted_on payee description amount status document suggestion],
                 lookups: [ [ "suggestions", "What the app would do with the line, best first: a rule, a matching document or transfer, what the books remember about the payee",
                              %w[kind confident target label coding] ] ],
                 actions: [ [ "accept_suggestion", "kind (rule, document, transfer_side or memory), target_id (the suggestion's target; none for memory), billable_to: does a confident suggestion the line has now" ],
                            [ "match", "document_id (an invoice or bill to settle, or the expense, deposit or transfer the line already is), amount (part of the line)" ],
                            [ "categorize", "account_id, contact_name, memo, tax_rate_id, billable_to, tracking_option_ids: makes the expense or deposit the line is" ],
                            [ "transfer", "other_bank_account_id (makes the transfer) or transfer_document_id (links one)" ],
                            [ "allocate", "--data with allocations: [{document_id, amount}] and remainder: {account_id, contact_name}" ],
                            "ignore", "unmatch" ]),
    Resource.new(name: "bank_rules", about: "Rules that code statement lines", filters: {},
                 columns: %w[id name active auto_apply action_kind account_id contact_id conditions], writes: ALL,
                 collection_actions: [ [ "apply", "Run the rules over every line still waiting" ] ],
                 fields: %w[name active auto_apply match_all amount_sign bank_account_id action_kind account_id contact_id billable_to_id tax_rate_id transfer_bank_account_id tracking_option_ids] +
                         [ "conditions (each: id, field, operator, value, value_to; use --data)" ]),
    Resource.new(name: "recurring_invoices", about: "Invoices made on a schedule", filters: {},
                 columns: %w[id client_name frequency interval next_run_on end_on active], writes: ALL, actions: %w[run],
                 fields: %w[contact_id client_name frequency interval next_run_on end_on net_days active approve_on_generate email_on_generate] +
                         [ "lines (each: id, description, quantity, unit_amount, account_id, tax_rate_id, tracking_option_ids)" ]),
    Resource.new(name: "history", about: "The audit log: who changed what, newest first", list_only: true,
                 filters: { "kind" => "Document, Payment, Contact, BankAccount, Plutus::Account, OrganizationSettings, User, Import or ApiToken",
                            "user_id" => "Changes by this person", "subject_type" => "With --subject-id: one record's history (Document, Contact, ...)",
                            "subject_id" => "The record's id", "from" => "On or after this date (2026-05-01)", "to" => "On or before this date" },
                 columns: %w[at actor kind subject_label action summary]),
    Resource.new(name: "budgets", about: "Budgets; show one for its figures by account and month", filters: {},
                 columns: %w[id name tracking_option_id first_month last_month], writes: ALL,
                 fields: [ "name", "tracking_option_id", "lines (each: account_id, month as 2026-01, amount; a null amount clears that figure; use --data)" ]),
    Resource.new(name: "saved_reports", about: "Reports saved under a name (run one with `pd reports saved ID`)", filters: {},
                 columns: %w[id name report_type favorite options])
  ].freeze
end
