require "./tables"

# Shared driver for the generator scripts in this directory.
#
# Walks the capability tables in `tables.cr` and hands every script the
# aliases of each capability together with the `Unibilium::Entry` constant
# they map to, so a script only has to decide what source line to print for
# an alias. Duplicate detection, the method-name restrictions and the file
# skeleton live here so the three scripts can't drift apart.
module Support
  module Generator
    # The tables with the `Unibilium::Entry` namespace their constants live in.
    GROUPS = {
      {"Boolean", Support.bool},
      {"Numeric", Support.int},
      {"String", Support.str},
    }

    # Capability names that are Crystal keywords and can't be defined as
    # methods even with an explicit receiver.
    RESERVED = %w[as]

    # Prints the `src/<name>.cr` skeleton around the output of the block.
    #
    # The block is called once per capability with the group name (`"Boolean"`,
    # `"Numeric"` or `"String"`) and the capability's aliases as `{name, const}`
    # pairs, where *const* is the fully qualified `Unibilium::Entry` constant.
    #
    # With *methods* the aliases are filtered and adjusted so each *name* is a
    # valid method name: aliases that aren't identifiers (`"5i"`, `"as"`) are
    # dropped, and capitalized ones (`"HC"`, `"kBEG"`) get a `_` prefix so they
    # don't parse as constants.
    def self.emit(open : String, close : String, methods : Bool, &)
      puts "class Unibilium\n  class Terminfo\n    class Shim\n      #{open}"

      seen = Set(String).new
      GROUPS.each do |group, table|
        table.each do |entry|
          const = "::Unibilium::Entry::#{group}::#{entry[1].capitalize}"

          aliases = [] of {String, String}
          entry.each_with_index do |name, i|
            # Column 0 is the CamelCase name; skip duplicates within the entry
            # (many capabilities have identical terminfo and termcap names).
            next if i == 0 || entry[1...i].includes?(name)

            if methods
              next if name !~ /\A[a-zA-Z]\w*\z/ || RESERVED.includes?(name)
              name = "_#{name}" if name[0].ascii_uppercase?
            end

            raise "Already exists: #{name}" unless seen.add?(name)
            aliases << {name, const}
          end

          yield group, aliases
          puts
        end
      end

      puts "      #{close}\n    end\n  end\nend"
    end
  end
end
