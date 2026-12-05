---
name: pd
description: Read the user's accounting books (Partita Doppia) from the command line with `pd`. Use for any question about their invoices, bills, contacts, accounts, bank lines or financial reports.
---

# pd

`pd` reads the user's Partita Doppia books through its API. It reads; with a token made for writing it also changes them.

- Always pass `--json` and read the JSON. Without it the output is laid out for a person.
- Start with `pd me --json` to confirm the tool is set up and see whether the token may write.
- If a command fails, the reason is on standard error (JSON with `--json`) and the exit status
  is 1. "Not set up yet" means the user must run `pd configure` themselves: never ask for,
  print or store their token.
- `pd describe` prints everything below as JSON (commands, filters, conventions); run it
  when unsure what exists. `pd help` and `pd <resource> help list` are the same for a person.
- Reading is always safe. Writing changes the user's real books: do it only when they asked
  for that change, say what you are about to change first, and never guess an id.

## Commands

    pd me --json              who the token acts as
    pd organization --json    the organization: financial year end, lock date, control accounts
    pd reconciliation --json  each bank account: books, statement, difference, lines waiting

Every list works the same way:

    pd <resource> list --json [filters] [--limit N] [--updated-since TIME]
    pd <resource> show ID --json

| Resource | What it is | Filters |
| --- | --- | --- |
| `accounts` | the chart of accounts; `show` adds the balance | `--type`, `--archived true/false`, `--search` |
| `contacts` | customers and vendors | `--kind customer/vendor`, `--search` |
| `tax-rates` | tax rates | |
| `tracking-categories` | tracking categories with their options | |
| `bank-accounts` | bank accounts and cards; `show` adds the balance in the books | `--archived true/false` |
| `invoices` | sales invoices, with lines; `show` adds payments and history | `--status draft/open/overdue/partial/paid/unpaid/voided`, `--from`, `--to`, `--contact-id`, `--number` |
| `bills` | bills to pay, same shape | `--status draft/open/partial/paid/unpaid/voided`, `--from`, `--to`, `--contact-id`, `--number` |
| `expenses` | money spent straight from a bank account | `--from`, `--to`, `--contact-id`, `--bank-account-id`, `--status voided` |
| `deposits` | money received straight into a bank account | same as expenses |
| `transfers` | money moved between bank accounts | `--from`, `--to`, `--status voided` |
| `journal-entries` | manual journals; lines are `debit` and `credit` | `--from`, `--to`, `--status voided` |
| `payments` | payments on invoices (`received`) and bills (`made`) | `--document-id`, `--bank-account-id`, `--from`, `--to` |
| `bank-transactions` | statement lines as the bank sent them; `document` and `payment_ids` say what each was matched to, `suggestion` what the app would do with one still waiting | `--status unmatched/matched/ignored`, `--bank-account-id`, `--from`, `--to`, `--search` |
| `bank-rules` | rules that code statement lines, with their conditions | |
| `recurring-invoices` | invoices made on a schedule, with their lines | |
| `history` | the audit log, newest first (list only) | `--kind`, `--user-id`, `--subject-type` with `--subject-id`, `--from`, `--to` |
| `budgets` | budgets; `show` has a figure per account and month | |
| `saved-reports` | reports saved under a name; run one with `pd reports saved ID` | |

A document's `status` is where it stands (an invoice: draft, open, overdue, partial, paid,
voided). `total` includes tax; `balance_due` is what is still owed. Dates are `YYYY-MM-DD`.
A list without `--status` includes drafts and voided documents: filter, or read `status`.

Money is a decimal string ("900.00"), never a float. Ids are what other records point at
(`account_id`, `contact_id`). A list reads every page; use `--limit` when a few will do.

## Reports

    pd reports list --json                        every report: key, what it requires, the options it reads
    pd reports show KEY --json [settings]         run one
    pd reports saved ID --json                    run a report saved in the web app (`pd saved-reports list`)

Settings: `--from`/`--to` or `--preset` (last_month, this_quarter, year_to_date,
last_financial_year, ...) for a period; `--as-of` for a point-in-time report (balance sheet,
trial balance, agings); `--basis cash`; `--account-id`, `--tracking-category-id`,
`--bank-account-id`, `--contact-id` for a report about one of those (`requires` in the list
says which); anything else the report lists goes as `--set name=value` (for example
`--set compare_count=2 detail=1`).

A report is `{ title, subtitle, options, columns, rows }`. `options` is what it actually ran
with. Each row has a `kind` (`section`, `row`, `subtotal`, `total`, `note`) and `cells` that
line up with `columns`; a row about an account carries `account_id`, and a row that is one
transaction carries `record` (`{ "type": "invoice", "id": 12 }`), which `pd invoices show 12`
opens. Common keys: `profit_and_loss`, `balance_sheet`, `trial_balance`, `general_ledger`
(account transactions), `accounts_receivable_aging`, `accounts_payable_aging`,
`cash_summary`, `bank_reconciliation`, `budget_variance`. `cash_projection` is not a table:
it answers balances, `items` and `weeks`.

Use a report for totals and balances; never add up a document list yourself when a report
gives the figure.

## Writing

Needs a write token (`pd me --json` → `token.scope`). Every write is recorded in the books'
history under the user's name and the token's.

    pd <resource> create field=value ... --json
    pd <resource> update ID field=value ... --json     only the fields given change
    pd <resource> delete ID --json

`true`, `false` and `null` are read as such; anything else is text. For a body with lists
inside use `--data '<json>'` (or `--data -` and pipe it in). A refusal exits 1 with
`{ "error": { "code", "message", "fields" } }` and changes nothing; an unknown field is
refused, not ignored. `pd describe` gives each resource's writable `fields`.

| Resource | Writes | Notes |
| --- | --- | --- |
| `contacts` | create, update, delete | one with documents can't be deleted |
| `accounts` | create, update | `type` is fixed once made; `archived=true/false` instead of delete |
| `tax-rates` | create, update, delete | `rate` is a fraction: 0.1 is 10% |
| `tracking-categories` | create, update, delete | `options` is a list; one in use is deactivated (`active=false`), not deleted |
| `bank-accounts` | create, update | `archived=true/false` instead of delete |
| `invoices`, `bills` | create, update, delete, `approve ID`, `void ID` | made as a draft unless `approve=true`; a draft posts nothing |
| `expenses`, `deposits` | create, update, delete, `void ID` | post at once; `bank_account_id` defaults to the usual account |
| `transfers` | create, update, delete, `void ID` | `total`, `from_bank_account_id`, `to_bank_account_id`; no lines |
| `journal-entries` | create, update, delete, `void ID` | lines are `account_id` with `debit` or `credit`; they must balance |
| `payments` | create, delete | `document_id` (an approved invoice or bill) and `amount`; never changed, only removed |

Documents:

    pd invoices create contact_id=4 date=2026-06-01 --json \
       --line "description='Consulting' quantity=2 unit_amount=500 account_id=12 tax_rate_id=1" \
       --line "description=Travel unit_amount=80 account_id=12 tracking_option_ids=3,7"

- One `--line` a line. On an update, the lines given become the document's lines: `id=N`
  keeps and changes that line, a line without an id is added, any other line is removed.
  Leave `--line` out to leave the lines alone.
- `contact_name=...` finds the contact by name or makes it; prefer `contact_id` when you know it.
- Amounts are before tax; the API works out tax and totals. Never send `total` (except a transfer).
- `void` undoes a document and its payments and keeps it; `delete` removes one nothing is
  settled against. Prefer `void` for anything that was approved.
- Dates on or before the books' lock date (`pd organization`) are refused.
- When a create might be retried, pass `--idempotency-key <unique name>`: the same request
  under the same key is done once and answered the same.

## Reconciling

    pd bank-statements import FILE [--bank-account-id N] --json    CSV, OFX or QFX; lines already there are skipped
    pd bank-transactions list --status unmatched --json            what is waiting
    pd reconciliation --json                                       books beside statement, per account

Each waiting line carries `suggestion`: the app's best idea of what it is (`null` when it has none).
`pd bank-transactions suggestions ID --json` lists them all, best first, each with a `kind` (`rule`,
`document`, `transfer_side`, `transfer_pair`, `memory`), a `target`, whether it is `confident`, and the
`coding` it would make (`account_id`, `contact_name`, `tax_rate_id`, `tracking_option_ids`, `memo`,
`billable_to`).

- **A confident suggestion: accept it.** `pd bank-transactions accept-suggestion ID kind=K target_id=N`
  (`memory` has no target; add `billable_to=Customer` to flag a cost for a customer, `billable_to=`
  for none). The app re-reads the books first and refuses one that no longer holds.
- **One that is not confident is a hint.** It can't be accepted. If you agree with it after looking,
  do it yourself with the commands below, using its `target` or `coding`; if you are not sure, leave
  the line and tell the user.
- What you code yourself never becomes a suggestion later: the app learns payees only from what the
  user does in the pages. So don't expect your own earlier codings to come back as `memory`.

For a line with no suggestion you trust (amounts are in the statement's sign: money in is positive):

| The line is... | Command |
| --- | --- |
| payment of an invoice or bill | `pd bank-transactions match ID document_id=N` (`amount=` for part of it) |
| several invoices or bills at once | `pd bank-transactions allocate ID --data '{"allocations":[{"document_id":9,"amount":"250"}],"remainder":{"account_id":12,"contact_name":"Acme"}}'` |
| a cost or income with no document yet | `pd bank-transactions categorize ID account_id=N contact_name=... memo=...` (makes the expense or deposit) |
| a move between the user's own accounts | `pd bank-transactions transfer ID other_bank_account_id=N` |
| not theirs to reconcile | `pd bank-transactions ignore ID` |
| done wrongly | `pd bank-transactions unmatch ID` |

Look for the document first (`pd invoices list --status unpaid`, `pd bills list --status unpaid`)
before categorizing: a line that pays an invoice must be matched, not coded as new income.
`pd bank-rules list/create/update/delete` manages the rules that code lines by themselves, and
`pd bank-rules apply` runs them over what is waiting. An expense rule can carry `billable_to_id` (a
customer's contact id): every expense it makes is flagged for that customer, and accepting its
suggestion without saying `billable_to` uses the rule's.

## The rest

| To... | Command |
| --- | --- |
| email an invoice (PDF attached; marks it sent) | `pd invoices send-email ID to=a@x.example[,b@x.example] [subject=...] [body=...] [copy_to=...]` |
| mark an invoice sent some other way, or not sent | `pd invoices mark-sent ID`, `pd invoices mark-unsent ID` |
| email a customer their statement | `pd statements send contact_id=N email=... [from=... to=...] [kind=outstanding]` |
| write a recurring invoice; make its invoice now | `pd recurring-invoices create/update/delete`, `pd recurring-invoices run ID` |
| write a budget's figures | `pd budgets create/update --data '{"name":"2027","lines":[{"account_id":12,"month":"2027-01","amount":"2000"}]}'` (a null amount clears a figure; figures not named stay) |
| move lines from one account to another | `pd recodings find --account-id N [--from --to --vendor-id --customer-id --kind]`, then `pd recodings apply account_id=N to_account_id=M line_keys=key1,key2` |
| flag found costs as billable to a customer | `pd recodings apply account_id=N bill_to=CONTACT_ID line_keys=...` |

Sending email reaches a real customer: only when the user asked for that email to go, to an
address they gave or that is on the contact. It is capped at 30 an hour.

Not in pd: making or changing saved reports, share links for invoices, people and tokens, the
Xero and bank feed connections, attachments. Those are done in the web app.
