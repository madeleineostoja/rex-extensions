std = "lua51"
globals = { "rex" }
max_line_length = false

files["**/spec/*_spec.lua"] = { std = "lua51+busted" }
