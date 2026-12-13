# Rex Extensions

Each directory under `extensions/` is a standalone Rex Lua 5.1 package. Do not introduce dependencies between packages. Keep Rex API calls, command execution and decision logic separate enough to verify without simulating the application.

Run `mise install`, `mise run setup` and `mise run check` for local validation. Check Rex config loading with an isolated init file. Use disposable repositories and Rex state when testing destructive flows; do not edit personal configuration.

Plans and scratch fixtures belong in ignored `tmp/`.
