module PartitaDoppiaCli
  # How an answer is printed for a person: a record as "name  value" lines,
  # a list as a table. `--json` skips all of this.
  module Output
    module_function

    def record(hash, indent: 0)
      width = hash.keys.map { |k| label(k).length }.max.to_i
      hash.flat_map do |key, value|
        pad = " " * indent
        case value
        when Hash  then [ "#{pad}#{label(key)}" ] + record(value, indent: indent + 2)
        when Array
          if value.any? && value.all?(Hash)   # a record's lines, payments, history: a table of their own
            [ "#{pad}#{label(key)}" ] + table(value, value.flat_map(&:keys).uniq).map { |line| "#{pad}  #{line}" }
          else
            [ "#{pad}#{label(key).ljust(width)}  #{text(value.empty? ? nil : value)}" ]
          end
        else            [ "#{pad}#{label(key).ljust(width)}  #{text(value)}" ]
        end
      end
    end

    def table(rows, columns)
      return [ "Nothing." ] if rows.empty?
      cells  = rows.map { |row| columns.map { |c| text(row[c.to_s]) } }
      heads  = columns.map { |c| label(c).upcase }
      widths = heads.each_index.map { |i| ([ heads[i] ] + cells.map { |r| r[i] }).map(&:length).max }
      ([ heads ] + cells).map { |r| r.each_with_index.map { |cell, i| cell.ljust(widths[i]) }.join("  ").rstrip }
    end

    # A report: its title and period, then its table. Amounts sit to the right;
    # a section heading stands alone on its line.
    def report(report)
      columns = report["columns"]
      numeric = columns.map { |c| %w[money percent].include?(c["type"]) }
      heads   = columns.map { |c| c["label"].to_s.upcase }
      body    = report["rows"].reject { |row| row["kind"] == "section" }.map { |row| row["cells"].map(&:to_s) }
      widths  = heads.each_index.map { |i| ([ heads[i] ] + body.map { |cells| cells[i] }).map(&:length).max }
      line    = ->(cells) { cells.each_with_index.map { |cell, i| numeric[i] ? cell.to_s.rjust(widths[i]) : cell.to_s.ljust(widths[i]) }.join("  ").rstrip }
      rows    = report["rows"].map { |row| row["kind"] == "section" ? row["cells"].compact.first.to_s : line.call(row["cells"]) }
      [ report["title"], report["subtitle"], "", line.call(heads), *rows ].compact
    end

    def label(key) = key.to_s.tr("_", " ")

    # A line's best suggestion in a list: whether the app is sure, its kind and target id (what accept-suggestion takes), and its words.
    def suggestion(value)
      "#{value['confident'] ? 'sure' : 'maybe'}: #{[ value['kind'], value.dig('target', 'id') ].compact.join(' ')}, #{value['label']}"
    end

    def text(value)
      case value
      when nil   then "-"
      when true  then "yes"
      when false then "no"
      when Array then value.map { |v| v.is_a?(Hash) ? (v["name"] || v["description"] || v.values.compact.join(" ")) : v }.join(", ")
      when Hash
        if value.keys == %w[type id]  then "#{value['type']} #{value['id']}"
        elsif value.key?("confident") then suggestion(value)
        elsif value.key?("accounts")  then [ *value["accounts"], *value["tracking"], value["contact_name"] ].compact.join(" · ")   # a suggestion's coding
        else value.map { |k, v| "#{k}: #{text(v)}" }.join(", ")
        end
      else value.to_s
      end
    end
  end
end
