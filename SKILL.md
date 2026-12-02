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
