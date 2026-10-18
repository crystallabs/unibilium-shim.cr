require "./generator"

Support::Generator.emit("module AliasMethods", "end", methods: true) do |_group, aliases|
  aliases.each do |name, const|
    puts %(        def #{name}; #{const} end)
  end
end
