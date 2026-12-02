---
name: pd
description: Read the user's accounting books (Partita Doppia) from the command line with `pd`. Use for any question about their invoices, bills, contacts, accounts, bank lines or financial reports.
---

# pd

`pd` reads the user's Partita Doppia books through its API. It is read-only unless the
token was made for writing.

- Always pass `--json` and read the JSON. Without it the output is laid out for a person.
- Start with `pd me --json` to confirm the tool is set up and see whether the token may write.
- If a command fails, the reason is on standard error (JSON with `--json`) and the exit status
  is 1. "Not set up yet" means the user must run `pd configure` themselves: never ask for,
  print or store their token.
- `pd help` lists every command and `pd help <command>` its options.

## Commands

    pd me --json              who the token acts as
    pd organization --json    the organization, its financial year end and lock date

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

A document's `status` is where it stands (an invoice: draft, open, overdue, partial, paid,
voided). `total` includes tax; `balance_due` is what is still owed. Dates are `YYYY-MM-DD`.
A list without `--status` includes drafts and voided documents: filter, or read `status`.

Money is a decimal string ("900.00"), never a float. Ids are what other records point at
(`account_id`, `contact_id`). A list reads every page; use `--limit` when a few will do.
