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

It asks for the address of your books and the token, checks them, and saves them to
`~/.config/partita_doppia/config.yml`, readable by you only. `PD_URL` and `PD_TOKEN` in the
environment are used instead when set.

## Use

    pd me                 # who the token acts as, and what it may do
    pd organization       # the organization and how its books are kept
    pd help               # every command

Add `--json` to any command for the API's own answer, which is what a script or an agent
should read. A failure prints its reason to standard error and exits with status 1; with
`--json` the reason is JSON too.

## For agents

`SKILL.md` says when to reach for `pd` and how to use it.

## Development

    bundle exec rake test

Tests come first. HTTP is stubbed with WebMock; nothing in the tests talks to a real server.

## License

MIT.
