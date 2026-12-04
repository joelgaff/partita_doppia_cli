require "io/console"
require "thor"
require "shellwords"

module PartitaDoppiaCli
  # What every command shares: where it reads and prints, the configured
  # client, and printing an answer for a person or as JSON.
  class Base < Thor
    def self.exit_on_failure? = true
    def self.basename = "pd"

    # Thor prints help and its own complaints through a shell; ours writes
    # where the command was told to.
    class Shell < Thor::Shell::Basic
      def initialize(out, err)
        super()
        @out, @err = out, err
      end

      def stdout = @out
      def stderr = @err
    end

    class_option :json, type: :boolean, desc: "Print what the API sent, as JSON"

    def initialize(args = [], local_options = {}, config = {})
      super
      @io = config[:io] || { env: ENV, out: $stdout, err: $stderr, input: $stdin }
    end

    no_commands do
      def config = @config ||= Config.new(env: @io[:env])

      def client
        raise NotConfigured unless config.complete?
        @client ||= Client.new(url: config.url, token: config.token)
      end

      def say(line = "") = @io[:out].puts(line)

      def ask_for(prompt)
        @io[:out].print(prompt)
        @io[:input].gets.to_s.strip
      end

      # A secret typed at a terminal shows as a dot a character (pasted ones too) and is never
      # echoed. Piped in, it is read as a line: nothing is watching.
      def ask_for_secret(prompt)
        input = @io[:input]
        return ask_for(prompt) unless input.respond_to?(:getch) && input.tty?
        @io[:out].print(prompt)
        typed = +""
        loop do
          case (key = input.getch)
          when nil, "\r", "\n" then break
          when "\u0003"         then say; raise UsageError, "Stopped; nothing was saved."   # ctrl-c
          when "\u007F", "\b"  then @io[:out].print("\b \b") if typed.chop!               # rub the last dot out
          else
            next if key.ord < 32   # arrows and other keys that type nothing
            typed << key
            @io[:out].print("•")
          end
          @io[:out].flush
        end
        say
        typed.strip
      end

      def show(record)
        options[:json] ? say(JSON.pretty_generate(record)) : Output.record(record).each { |line| say(line) }
      end

      def show_list(records, columns)
        options[:json] ? say(JSON.pretty_generate(records)) : Output.table(records, columns).each { |line| say(line) }
      end
    end

    no_commands do
      # The body of a write: --data's JSON object (from standard input when it is "-"), with field=value pairs on top.
      def body_from(pairs)
        body = {}
        if (data = options[:data])
          data = @io[:input].read if data == "-"
          body = JSON.parse(data)
          raise UsageError, "--data must be a JSON object." unless body.is_a?(Hash)
        end
        pairs.each do |pair|
          name, value = pair.split("=", 2)
          raise UsageError, "Fields go as field=value; got #{pair.inspect}." if name.to_s.empty? || value.nil?
          body[name] = { "true" => true, "false" => false, "null" => nil }.fetch(value, value)
        end
        lines = Array(options[:line]).map { |line| line_from(line) }
        body["lines"] = lines if lines.any?
        raise UsageError, "Nothing to send: give fields as field=value, or --data '<json>'." if body.empty?
        body
      rescue JSON::ParserError
        raise UsageError, "--data is not JSON."
      end

      # One line of a document: "description='Consulting work' quantity=2 unit_amount=500 account_id=12".
      # tracking_option_ids takes several, with commas.
      def line_from(text)
        Shellwords.split(text).to_h do |pair|
          name, value = pair.split("=", 2)
          raise UsageError, "A --line is field=value pairs in one argument; got #{text.inspect}." if name.to_s.empty? || value.nil?
          [ name, name == "tracking_option_ids" ? value.split(",") : value ]
        end
      end
    end

    private

    # A subcommand is a new object; hand it the same input and output.
    def _shared_configuration = super.merge(io: @io)
  end

  # `pd reports`: the catalogue, any report in it, and saved reports.
  class Reports < Base
    namespace "reports"
    def self.banner(command, *) = "pd reports #{command.usage}"

    SETTINGS = {
      "from" => "Start date (2026-01-01)", "to" => "End date", "as_of" => "The date of a point-in-time report (balance sheet, agings)",
      "preset" => "A named period: last_month, this_quarter, year_to_date, last_financial_year, ...", "basis" => "accrual or cash",
      "account_id" => "The account, for a report about one", "tracking_category_id" => "The tracking category, for a report about one",
      "bank_account_id" => "The bank account, for a report about one", "contact_id" => "The contact, for a report about one",
      "budget_id" => "The budget to show or compare against"
    }.freeze

    desc "list", "Every report there is, and what each takes"
    def list = show_list(client.get("/reports"), %w[key title requires options])

    desc "show KEY", "Run a report (keys are in `pd reports list`)"
    SETTINGS.each { |name, about| method_option name, type: :string, desc: about }
    method_option :set, type: :array, desc: "Any other option the report lists, as name=value (compare_count=2 detail=1)"
    def show_report(key)
      settings = SETTINGS.keys.to_h { |name| [ name.to_sym, options[name] ] }
      Array(options[:set]).each do |pair|
        name, value = pair.split("=", 2)
        raise UsageError, "--set takes name=value pairs; got #{pair.inspect}." if name.to_s.empty? || value.nil?
        settings[name.to_sym] = value
      end
      print_report(client.get("/reports/#{key}", **settings))
    end
    map "show" => :show_report

    desc "saved ID", "Run a saved report (ids are in `pd saved-reports list`)"
    def saved(id) = print_report(client.get("/saved_reports/#{id}/report"))

    no_commands do
      def print_report(report)
        return say(JSON.pretty_generate(report)) if options[:json]
        (report["columns"] ? Output.report(report) : Output.record(report)).each { |line| say(line) }
      end
    end
  end

  class CLI < Base
    # Run `pd <args>` and return the exit status. Everything the command reads
    # or prints goes through what is passed here, which is how the tests drive it.
    def self.run(args, env: ENV, out: $stdout, err: $stderr, input: $stdin)
      start(args, io: { env: env, out: out, err: err, input: input }, shell: Base::Shell.new(out, err))
      0
    rescue Error => e
      err.puts(args.include?("--json") && e.is_a?(ApiError) ? JSON.pretty_generate(e.to_h) : e.message)
      1
    rescue SystemExit => e
      e.status
    end

    desc "version", "Print pd's version"
    def version = say("pd #{VERSION}")

    desc "configure", "Set the address of your books and an API token"
    long_desc "Asks for the address (e.g. https://books.example.com) and a token made under Settings, API tokens. " \
              "Checks them against the server before saving."
    def configure
      url   = ask_for("Address of your books: ")
      token = ask_for_secret("API token: ")
      me = Client.new(url: url.sub(%r{/+\z}, ""), token: token).get("/me")
      config.save(url: url, token: token)
      say "Signed in as #{me.dig('user', 'name') || me.dig('user', 'email_address')} (#{me.dig('token', 'scope')} token \"#{me.dig('token', 'name')}\")."
      say "Saved to #{config.path}."
    end

    desc "me", "Who the token acts as and what it may do"
    def me = show(client.get("/me"))

    desc "organization", "The organization the token belongs to"
    def organization = show(client.get("/organization"))

    desc "reconciliation", "Each bank account's books beside its statement, and what is waiting"
    def reconciliation
      show_list(client.get("/reconciliation"), %w[bank_account_id name ledger_balance statement_balance difference unmatched_count unmatched_total])
    end

    desc "bank-statements import FILE", "Bring a bank statement in: CSV, OFX or QFX"
    subcommand "bank_statements", (Class.new(Base) do
      namespace "bank_statements"
      def self.banner(command, *) = "pd bank-statements #{command.usage}"

      desc "import FILE", "Read a statement file and add its lines; ones already there are skipped"
      method_option :bank_account_id, type: :string, desc: "The bank account it is for (an OFX file may name its own)"
      define_method(:import) do |file|
        raise UsageError, "No such file: #{file}" unless File.file?(file)
        show(client.post("/bank_statements", { "content" => File.read(file), "filename" => File.basename(file), "bank_account_id" => options[:bank_account_id] }.compact))
      end
    end)

    desc "statements send field=value ...", "Email a customer their statement"
    subcommand "statements", (Class.new(Base) do
      namespace "statements"
      def self.banner(command, *) = "pd statements #{command.usage}"

      desc "send field=value ...", "contact_id, email, and from/to or kind=outstanding"
      method_option :data, type: :string, desc: "The body as JSON"
      define_method(:send_statement) { |*pairs| show(client.post("/statements", body_from(pairs))) }
      map "send" => :send_statement
    end)

    desc "recodings SUBCOMMAND", "Find the lines on an account, then move them or flag them billable"
    subcommand "recodings", (Class.new(Base) do
      namespace "recodings"
      def self.banner(command, *) = "pd recodings #{command.usage}"
      find = { "account_id" => "The account the lines are on", "from" => "Dated on or after", "to" => "Dated on or before",
               "customer_id" => "For this customer (or none)", "vendor_id" => "From this vendor", "kind" => "invoices or costs" }

      desc "find", "The lines on one account, with the key each is recoded by"
      find.each { |name, about| method_option name, type: :string, desc: about }
      define_method(:find) do
        found = client.get("/recodings", **find.keys.to_h { |name| [ name.to_sym, options[name] ] })
        options[:json] ? say(JSON.pretty_generate(found)) : Output.table(found["lines"], %w[key document date name description amount]).each { |line| say(line) }
      end

      desc "apply field=value ...", "account_id, line_keys (with commas), and to_account_id and/or bill_to"
      method_option :data, type: :string, desc: "The body as JSON"
      define_method(:apply) do |*pairs|
        body = body_from(pairs)
        body["line_keys"] = body["line_keys"].split(",") if body["line_keys"].is_a?(String)
        show(client.post("/recodings", body))
      end
    end)

    desc "describe", "Everything pd can do, as JSON: for an agent finding its way"
    def describe = say(JSON.pretty_generate(Describe.new(configured: config.complete?).to_h))

    desc "reports SUBCOMMAND", "Financial reports: list them, run one, run a saved one"
    subcommand "reports", Reports

    # `pd <resource> list` and `pd <resource> show ID`, one pair per entry in RESOURCES.
    RESOURCES.each do |resource|
      commands = Class.new(Base) do
        namespace resource.name

        desc "list", "List #{resource.about.downcase}"
        resource.flags.each { |flag, _, about| method_option flag, type: :string, desc: about }
        method_option :limit, type: :numeric, desc: "Stop after this many (every page is read otherwise)"
        define_method(:list) do
          filters = resource.flags.to_h { |flag, param, _| [ param.to_sym, options[flag] ] }
          show_list(client.list(resource.path, limit: options[:limit], **filters), resource.columns)
        end

        unless resource.list_only
          desc "show ID", "Show one, in full"
          define_method(:show_one) { |id| show(client.get("#{resource.path}/#{id}")) }
          map "show" => :show_one
        end

        if resource.writes?(:create)
          desc "create field=value ...", "Make one (fields: #{Array(resource.fields).join(', ')})"
          method_option :data, type: :string, desc: "The whole body as JSON, or - to read it from standard input"
          method_option :line, type: :string, repeatable: true, desc: "One line of a document as field=value pairs; give it once a line"
          method_option :idempotency_key, type: :string, desc: "A name for this request: sent again under the same name, it is done once"
          define_method(:create) { |*pairs| show(client.post(resource.path, body_from(pairs), idempotency_key: options[:idempotency_key])) }
        end

        if resource.writes?(:update)
          desc "update ID field=value ...", "Change one; only the fields given change"
          method_option :data, type: :string, desc: "The fields as JSON, or - to read them from standard input"
          method_option :line, type: :string, repeatable: true, desc: "The document's lines from now on, one a flag; id=N keeps and changes that line"
          define_method(:update) { |id, *pairs| show(client.patch("#{resource.path}/#{id}", body_from(pairs))) }
        end

        if resource.writes?(:delete)
          desc "delete ID", "Remove one"
          define_method(:delete) do |id|
            client.delete("#{resource.path}/#{id}")
            options[:json] ? say(JSON.generate("deleted" => true, "id" => id)) : say("Deleted.")
          end
        end

        about = { "run" => "Make its invoice now", "mark_sent" => "Mark it sent some other way than from here", "mark_unsent" => "Mark it not sent",
                  "approve" => "Approve a draft: it posts and can take payments", "void" => "Undo it and keep it for the record",
                  "ignore" => "Set the line aside: not ours to reconcile", "unmatch" => "Undo whatever the line was matched to or made into" }
        resource.action_list.each do |action, takes|
          desc "#{action.tr('_', '-')} ID#{' field=value ...' if takes}", takes || about.fetch(action)
          method_option :data, type: :string, desc: "The body as JSON, or - to read it from standard input" if takes
          define_method("act_#{action}") { |id, *pairs| show(client.post("#{resource.path}/#{id}/#{action}", (body_from(pairs) if pairs.any? || options[:data]))) }
          map action.tr("_", "-") => "act_#{action}", action => "act_#{action}"   # its own name may be a word Thor keeps (run)
        end

        Array(resource.lookups).each do |lookup, what, columns|
          desc "#{lookup.tr('_', '-')} ID", what
          define_method("look_#{lookup}") { |id| show_list(client.get("#{resource.path}/#{id}/#{lookup}"), columns) }
          map lookup.tr("_", "-") => "look_#{lookup}"
        end

        Array(resource.collection_actions).each do |action, what|
          desc action, what
          define_method("act_#{action}") { show(client.post("#{resource.path}/#{action}")) }
          map action => "act_#{action}"
        end

        define_singleton_method(:banner) { |command, *| "pd #{resource.command} #{command.usage}" }
      end

      desc "#{resource.command} SUBCOMMAND", resource.about
      subcommand resource.name, commands
    end
  end
end
