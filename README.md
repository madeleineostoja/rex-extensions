# Rex Extensions

Two independent Lua extensions for [Rex](https://www.superlogical.com/rex/) on macOS. Install either or both.

- [**Add to Chat**](extensions/add-to-chat/README.md) quotes copied text in your chat draft. Reply to several passages before sending one message.
- [**Worktrees**](extensions/worktrees/README.md) opens each Git worktree in a separate tab. Switch branches without disturbing a running build or dev server in another checkout.

## Install

Both extensions run on the local Rex server and need no extra Lua packages. Add to Chat uses the macOS clipboard via `pbpaste`. Worktrees requires Git and [Worktrunk](https://worktrunk.dev/) (`wt`) on the server’s `PATH`. You can also [set the path to `wt`](extensions/worktrees/README.md#install) explicitly.

1. From the repository root, copy the folders you want next to your Rex `init.lua`. For the default location:

   ```sh
   mkdir -p ~/.config/rex
   cp -R extensions/add-to-chat ~/.config/rex/
   cp -R extensions/worktrees ~/.config/rex/
   ```

2. Add one line per installed extension to `~/.config/rex/init.lua`:

   ```lua
   require("add-to-chat").setup()
   require("worktrees").setup()
   ```

3. Check the config and reload it if the check passes:

   ```sh
   rex config check && rex config reload
   ```

Open the Rex command palette to try the extensions. Choose **Add to Chat** with [a passage on the clipboard](extensions/add-to-chat/README.md#quote-a-passage), or choose **Worktrees** from [a terminal in a Git checkout](extensions/worktrees/README.md#switch-or-create).

## Development

Install [mise](https://mise.jdx.dev/), then run from the repository root:

```sh
mise install
mise run setup
mise run check
```

`mise run check` checks formatting, runs Luacheck and runs the Busted tests. Use `mise run format` to apply formatting.

[MIT licence](LICENSE)
