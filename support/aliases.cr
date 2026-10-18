require "./generator"

Support::Generator.emit("Aliases = {", "}", methods: false) do |_group, aliases|
  aliases.each do |name, const|
    puts %(        "#{name}" => #{const},)
  end
end
