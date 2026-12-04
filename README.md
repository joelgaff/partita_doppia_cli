# pd

The command line for [Partita Doppia](https://github.com/joelgaff/partita_doppia)'s books. It
reads an installation through its JSON API (`/api/v1`), and is made for a person at a terminal
and for an agent working on that person's behalf.

## Install

Ruby 3.2 or later.

    git clone https://github.com/joelgaff/partita_doppia_cli
    cd partita_doppia_cli
    bundle install
    bundle exec rake install     # puts `pd` on your PATH

## Set up

In the web app, open Settings → API tokens and make a token. It is shown once. Then:

    pd configure

It asks for the address of your books and the token (shown as dots as you type or paste), checks them, and saves them to
`~/.config/partita_doppia/config.yml`, readable by you only. `PD_URL` and `PD_TOKEN` in the
environment are used instead when set.

## Use

    pd me                                  # who the token acts as, and what it may do
    pd organization                        # the organization and how its books are kept
    pd contacts list --kind customer       # a list, narrowed
    pd contacts list --search acme
    pd contacts show 12                    # one record, in full
    pd accounts list --type expense --archived false
    pd help                                # every command
    pd contacts help list                  # one command's options

    pd invoices list --status overdue      # also draft, open, partial, paid, unpaid, voided
    pd invoices show 42                    # with its lines, payments and history
    pd expenses list --from 2026-01-01 --to 2026-03-31
    pd payments list --document-id 42

    pd reports list                        # every report, and what each takes
    pd reports show profit_and_loss --preset last_quarter --basis cash
    pd reports show balance_sheet --as-of 2026-03-31
    pd reports show account_summary --account-id 12 --set compare_count=2
    pd reports saved 4                     # a report saved in the web app

    pd bank-transactions list --status unmatched
    pd reconciliation                      # each bank account's books beside its statement
    pd history list --kind Contact --from 2026-03-01
    pd describe                            # everything pd can do, as JSON

Every list is `pd <resource> list` and `pd <resource> show ID`: `accounts`, `contacts`,
`tax-rates`, `tracking-categories`, `bank-accounts`, `invoices`, `bills`, `expenses`,
`deposits`, `transfers`, `journal-entries`, `payments`, `bank-transactions`, `bank-rules`,
`recurring-invoices`, `history` (list only), `budgets`, `saved-reports`. A list reads every page unless
`--limit` stops it, and takes `--updated-since 2026-05-01T00:00:00Z`.

Add `--json` to any command for the API's own answer, which is what a script or an agent
should read. A failure prints its reason to standard error and exits with status 1; with
`--json` the reason is JSON too.

## Writing

With a token made for writing (Settings → API tokens, "Read and write"):

    pd contacts create "name=Birch Co" kind=vendor email=ap@birch.example
    pd contacts update 12 phone=555-0100
    pd contacts delete 12
    pd accounts update 40 archived=true
    pd tracking-categories create --data '{"name":"Region","options":[{"name":"North"},{"name":"South"}]}'

    pd invoices create contact_id=4 date=2026-06-01 \
       --line "description='Consulting' quantity=2 unit_amount=500 account_id=12"
    pd invoices approve 9
    pd payments create document_id=9 amount=400 paid_on=2026-06-10
    pd expenses create "contact_name=Landlord" --line "description=Rent unit_amount=900 account_id=40"
    pd invoices void 9

    pd bank-statements import ~/Downloads/june.qfx          # or a CSV with --bank-account-id 2
    pd bank-transactions list --status unmatched
    pd bank-transactions suggestions 71                     # what the app would do with the line, best first
    pd bank-transactions accept-suggestion 71 kind=document target_id=9   # take up a confident one
    pd bank-transactions match 71 document_id=9             # settle an invoice or bill with the line
    pd bank-transactions categorize 72 account_id=40 "contact_name=Landlord" memo="June rent"
    pd bank-transactions transfer 73 other_bank_account_id=3
    pd bank-transactions unmatch 71
    pd bank-rules apply

    pd recurring-invoices run 3                             # make its invoice now
    pd invoices send-email 9 to=billing@acme.example        # with the PDF; marks it sent
    pd statements send contact_id=4 email=billing@acme.example kind=outstanding
    pd recodings find --account-id 40 --from 2026-01-01     # lines on an account, with their keys
    pd recodings apply account_id=40 to_account_id=41 line_keys=line_item_7,line_item_8

Fields go as `field=value`; `true`, `false` and `null` are read as such and anything else is
text. A body with lists inside goes as `--data '<json>'`, or `--data -` to read it from
standard input. A document's lines go one `--line` each, as `field=value` pairs in one quoted
argument. `--idempotency-key NAME` on a create makes a repeat of the same request safe: it is
done once. A refused write changes nothing and says why. `pd describe` lists which
resources can be written and with which fields.

## For agents

`SKILL.md` says when to reach for `pd` and how to use it; copy or link it into your agent's
skills directory. `pd describe` prints every command, filter and convention as JSON, built
from the same tables the commands are, so an agent can find its way without reading this.

## Development

    bundle exec rake test

Tests come first. HTTP is stubbed with WebMock; nothing in the tests talks to a real server.

## License

MIT.
