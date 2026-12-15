# Rex Extensions

Two extensions for local [Rex](https://www.superlogical.com/rex/) sessions on macOS. Use either one or both.

## [Repositories](extensions/repositories/README.md)

**One session per Git repository, one tab per worktree.** Search your local projects by name and pick up where you left off. Rex takes you back to the session you already have open, with your terminals still running.

- Find repositories in your home folder or choose which folders to search.
- Switch between existing worktrees or type a branch name to start a new one.
- Search GitHub pull requests and open one in a new or existing worktree.
- Preview cleanup of merged worktrees and branches, or choose individual worktrees to remove.

## [Add to Chat](extensions/add-to-chat/README.md)

Highlight part of your coding agent’s response and press a shortcut to quote it in your next message. Write your reply underneath, then quote another passage or send the draft when you’re ready.

Turn on **Copy on selection** in Rex for this workflow. Otherwise, copy the passage first.

## Install

You’ll need Git and the `rex` CLI. For **Repositories**, install [Worktrunk](https://worktrunk.dev/) to create and clean up worktrees.

### 1. Clone and link

Link the extensions next to your Rex [config file](https://www.superlogical.com/rex/docs/customize/config) so you can update both with one `git pull`. These commands use the default config folder. Skip the `ln` line for any extension you don’t want.

If you previously copied an extension into `~/.config/rex`, move that copy aside before linking it.

```sh
git clone https://github.com/madeleineostoja/rex-extensions.git ~/.local/share/rex-extensions
mkdir -p ~/.config/rex
ln -s ~/.local/share/rex-extensions/extensions/repositories ~/.config/rex/
ln -s ~/.local/share/rex-extensions/extensions/add-to-chat ~/.config/rex/
```

### 2. Enable in Rex

Open or create `~/.config/rex/init.lua`. Include one setup line for each extension you linked:

```lua
require("repositories").setup()
require("add-to-chat").setup()
```

### 3. Check and reload

```sh
rex config check && rex config reload
```

### 4. Choose shortcuts

All commands are available in the command palette. For quicker access, assign keyboard shortcuts in Rex settings. Try **⌘O** for **Worktrees** and **⌘A** for **Add to Chat**, or choose other keys if you want to keep existing shortcuts like Select All.

## Update

The links point into your clone, so there’s no need to reinstall:

```sh
git -C ~/.local/share/rex-extensions pull --ff-only && rex config check && rex config reload
```

## Development

Install [mise](https://mise.jdx.dev/), then run these commands from the repository root:

```sh
mise install
mise run setup
mise run check
```

Use `mise run check` to check formatting, lint the code and run tests. Use `mise run format` to apply formatting.

[MIT licence](LICENSE)
