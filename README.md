# Rex Extensions

Two shortcuts for everyday work in [Rex](https://www.superlogical.com/rex/) on macOS. Install either extension or use both.

| Extension | What you can do |
| --- | --- |
| [**Add to Chat**](extensions/add-to-chat/README.md) | Quote several parts of an agent’s answer, write a reply under each one, and send a single message. |
| [**Repositories**](extensions/repositories/README.md) | Open a pull request in its own tab while your dev server keeps running on your current branch. |

## Install

Both extensions run in local Rex sessions. **Add to Chat** needs nothing extra. For **Repositories**, install Git and [Worktrunk](https://worktrunk.dev/).

1. From the root of this repository, copy the extensions you want into your Rex config folder. If you only want one, skip the other `cp` command.

   ```sh
   mkdir -p ~/.config/rex
   cp -R extensions/add-to-chat ~/.config/rex/
   cp -R extensions/repositories ~/.config/rex/
   ```

2. Add the matching lines to `~/.config/rex/init.lua`:

   ```lua
   require("add-to-chat").setup()
   require("repositories").setup()
   ```

3. Check and reload your config:

   ```sh
   rex config check && rex config reload
   ```

Open the Rex command palette and try [**Add to Chat**](extensions/add-to-chat/README.md#quote-a-passage) or [**Repositories**](extensions/repositories/README.md#find-repositories). You can also assign keyboard shortcuts in Rex settings.

## Development

Install [mise](https://mise.jdx.dev/), then run these commands from the repository root:

```sh
mise install
mise run setup
mise run check
```

Use `mise run check` to check formatting, lint the code and run tests. Use `mise run format` to apply formatting.

[MIT licence](LICENSE)
