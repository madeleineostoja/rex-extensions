# Rex Extensions

Two independent Lua extensions for [Rex](https://www.superlogical.com/rex/) on macOS.

[Annotate](#annotate) · [Worktrees](#worktrees) · [Install](#install)

## Annotate

Quote passages from an agent’s reply and add comments to your draft without sending it.

[![Annotate adds the selected text as a Markdown quote followed by your comment in the agent’s input.](docs/images/annotate.png)](extensions/annotate/README.md)

[Set up and use Annotate →](extensions/annotate/README.md#install)

## Worktrees

Open **Worktrees** from a Git checkout to switch tasks or start a new one. Each repository opens as a Rex session, with one tab per checkout. Use **Clean Up** to preview and run Worktrunk’s cleanup.

[Set up and use Worktrees →](extensions/worktrees/README.md#install)

## Install

Both extensions run on the local Rex server without extra Lua packages.

- **Annotate** uses `pbpaste`, built into macOS.
- **Worktrees** needs `git` on the server’s `PATH` and [Worktrunk](https://worktrunk.dev/) (`wt`) either on that `PATH` or [configured by absolute path](extensions/worktrees/README.md#install).

From the repository root, copy either or both folders next to your Rex `init.lua`. For the default location:

```sh
mkdir -p ~/.config/rex
cp -R extensions/annotate ~/.config/rex/
cp -R extensions/worktrees ~/.config/rex/
```

Add the matching lines to `~/.config/rex/init.lua`:

```lua
require("annotate").setup()
require("worktrees").setup()
```

Check and reload the config:

```sh
rex config check && rex config reload
```

In the Rex command palette, try [**Annotate Selection**](extensions/annotate/README.md#add-a-comment) on a passage you’ve copied, or open [**Worktrees**](extensions/worktrees/README.md#switch-or-create) from a Git checkout.

## Development

Install [mise](https://mise.jdx.dev/), then run:

```sh
mise install
mise run setup
mise run check
```

The checks cover formatting, linting and tests. Use `mise run format` to apply formatting.

[MIT licence](LICENSE)
