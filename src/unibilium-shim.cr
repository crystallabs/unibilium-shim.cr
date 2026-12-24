require "unibilium"

require "./aliases"
require "./alias_methods"
require "./run_methods"

class Unibilium
  class Terminfo
    class Shim
      VERSION = "2.1.0"

      # Methods that look up terminfo capabilities on `@terminfo` and return
      # their interpreted values. The per-capability methods (`bell`,
      # `cursor_address(10, 20)`, `columns?`, ...) are generated into
      # `run_methods.cr` as one-line wrappers around the `cap_*` helpers below,
      # which hold the actual logic.
      #
      # Interpretation: a boolean capability is present when it's `true`, a
      # numeric one when it's non-negative, and a string one when it isn't
      # NULL. The strict helpers raise for an absent capability, the `?` ones
      # return `nil`.
      module RunMethods
        private def unsupported(kind : String, name : String, entry) : NoReturn
          raise "#{kind} capability #{name} (#{@terminfo.name_for(entry)}) is unsupported in the current terminal"
        end

        private def cap_bool?(entry : ::Unibilium::Entry::Boolean) : Bool?
          @terminfo.get?(entry) || nil
        end

        private def cap_bool(entry : ::Unibilium::Entry::Boolean, name : String) : Bool
          cap_bool?(entry) || unsupported("Boolean", name, entry)
        end

        private def cap_num?(entry : ::Unibilium::Entry::Numeric) : Int32?
          v = @terminfo.get?(entry)
          v >= 0 ? v : nil
        end

        private def cap_num(entry : ::Unibilium::Entry::Numeric, name : String) : Int32
          cap_num?(entry) || unsupported("Numeric", name, entry)
        end

        # Without *args* returns a copy of the raw format string, with them
        # the string run with those parameters.
        private def cap_str?(entry : ::Unibilium::Entry::String, *args) : Bytes?
          @terminfo.get?(entry).try do |v|
            args.empty? ? cstr_to_slice(v).dup : @terminfo.run(v, *args)
          end
        end

        private def cap_str(entry : ::Unibilium::Entry::String, name : String, *args) : Bytes
          cap_str?(entry, *args) || unsupported("String", name, entry)
        end

        # Like `#cap_str?` but writes the result into *io* instead of
        # returning it. Returns `true` if the capability was written, or `nil`
        # if it's absent.
        private def cap_str?(io : IO, entry : ::Unibilium::Entry::String, *args) : Bool?
          @terminfo.get?(entry).try do |v|
            write_cap(io, v, *args)
            true
          end
        end

        private def cap_str(io : IO, entry : ::Unibilium::Entry::String, name : String, *args) : Bool
          v = @terminfo.get?(entry) || unsupported("String", name, entry)
          write_cap(io, v, *args)
          true
        end

        # Without *args* writes the string uninterpreted except for dropping
        # `$<...>` padding (e.g. in xterm's `flash`), which would otherwise
        # show up as text on the terminal. Formatting drops it by itself.
        #
        # Writes directly from the terminfo-owned memory; no copy is needed
        # since `IO#write` doesn't retain the slice.
        private def write_cap(io : IO, v : ::LibC::Char*, *args) : Nil
          return @terminfo.format(io, v, *args) unless args.empty?

          raw = cstr_to_slice(v)
          start = i = 0
          while i < raw.size
            if stop = padding_end(raw, i)
              io.write raw[start...i]
              start = i = stop
            else
              i += 1
            end
          end
          io.write raw[start..]
        end

        # If a padding marker (`$<` number with optional decimals, any of the
        # `*` and `/` flags, `>`) begins at *i*, returns the index just past it.
        private def padding_end(raw : Bytes, i : Int32) : Int32?
          return unless raw[i] == '$'.ord && raw[i + 1]? == '<'.ord
          i += 2
          return unless (c = raw[i]?) && (c.unsafe_chr.ascii_number? || c == '.'.ord)
          while c = raw[i]?
            i += 1
            return i if c == '>'.ord
            return unless c.unsafe_chr.ascii_number? || c.unsafe_chr.in?('.', '*', '/')
          end
        end

        # A read-only view of the NUL-terminated C string *v*. Callers that
        # hand the bytes out must `dup` it, as the memory is owned by terminfo.
        private def cstr_to_slice(v : ::LibC::Char*) : Bytes
          Slice.new(v, ::LibC.strlen(v), read_only: true)
        end
      end

      include RunMethods

      getter terminfo : ::Unibilium

      def initialize(@terminfo : ::Unibilium)
      end

      # Looks up the capability named *c* (either its long or short/aliased
      # name) and returns its interpreted value, or `nil` if the capability is
      # absent/disabled in the current terminal (or the name is unknown).
      #
      # Following the same interpretation as the run methods, booleans return
      # `true`/`nil`, numerics a non-negative `Int32`/`nil`, and strings their
      # `Bytes`/`nil`.
      def []?(c : String)
        case entry = Aliases[c]?
        in Nil                         then nil
        in ::Unibilium::Entry::Boolean then cap_bool?(entry)
        in ::Unibilium::Entry::Numeric then cap_num?(entry)
        in ::Unibilium::Entry::String  then cap_str?(entry)
        end
      end

      # Like `#[]?` but raises if the capability named *c* is unknown, absent,
      # or disabled in the current terminal.
      def [](c : String)
        self[c]? || raise "Capability #{c} is unsupported in the current terminal"
      end
    end
  end
end
