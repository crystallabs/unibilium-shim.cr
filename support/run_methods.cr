require "./generator"

# The generated methods are thin wrappers around the `cap_*` helpers defined
# in `src/unibilium-shim.cr`, which hold the actual lookup/interpretation
# logic shared by every capability.
Support::Generator.emit("module RunMethods", "end", methods: true) do |group, aliases|
  aliases.each do |name, const|
    case group
    when "Boolean"
      puts %(        def #{name}; cap_bool(#{const}, "#{name}") end)
      puts %(        def #{name}?; cap_bool?(#{const}) end)
    when "Numeric"
      puts %(        def #{name}; cap_num(#{const}, "#{name}") end)
      puts %(        def #{name}?; cap_num?(#{const}) end)
    else
      puts %(        def #{name}(*args); cap_str(#{const}, "#{name}", *args) end)
      puts %(        def #{name}?(*args); cap_str?(#{const}, *args) end)
      puts %(        def #{name}(io : IO, *args); cap_str(io, #{const}, "#{name}", *args) end)
      puts %(        def #{name}?(io : IO, *args); cap_str?(io, #{const}, *args) end)
    end
  end
end
