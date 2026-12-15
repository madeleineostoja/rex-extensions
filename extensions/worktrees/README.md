# Worktrees for Rex

Keep a dev server running on one branch while you fix a bug on another. **Worktrees** opens each Git checkout in its own tab and groups the tabs for a repository in one Rex session. You can open existing worktrees or create one without registering the repository first.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) session on macOS. The extension targets Rex API revision 37 and [Worktrunk](https://worktrunk.dev/) 0.83.0.

[Copy the extension and load it in Rex](../../README.md#install). The command palette works without shortcuts. To add shortcuts, include the bindings after setup in `init.lua`:

```lua
require("worktrees").setup()
rex.bind("alt+cmd+o", "worktrees")
rex.bind("alt+cmd+p", "projects")
```

The Rex server must be able to find `git` on its `PATH`. If it can’t find `wt`, replace the setup line with one that specifies the absolute path to your installation:

```lua
require("worktrees").setup({ wt = os.getenv("HOME") .. "/.nix-profile/bin/wt" })
```

## Switch or create

From a terminal in a Git checkout, choose **Worktrees** in the command palette or press **⌥⌘O** with the binding above.

- **Switch checkouts:** Select a worktree, including one created outside Rex. If the extension already has a tab for it, Rex focuses that tab.
- **Start a task:** Enter a branch name such as `fix/login`, or choose **New Worktree** directly from the command palette. If the branch has a checkout, Rex opens it. Otherwise Worktrunk checks out the existing branch or creates a new branch from its default base. To choose another base, use `wt switch` in a terminal.
- **Switch back:** Open **Worktrees** again and press Enter when **Previous** is first. This history tracks switches made through the extension, not ordinary Rex tab changes.

Closing a tab leaves the checkout on disk. To delete it, use [Remove Worktrees](#clean-up-finished-work).

## Switch repositories

Choose **Projects** (**⌥⌘P**) to resume a recent project or **Open Repository…** to enter a path. If you closed the project session, Rex opens the repository’s primary checkout. Closing a session doesn’t remove the project from the list.

To browse another repository without switching sessions, choose **Other Projects…** in **Worktrees**. Rex changes focus only when you open a checkout. This lets you start a session on a specific branch instead of the primary checkout.

**Which repository will a command use?** In a project session, commands use that project even if your shell is in another directory. Elsewhere, they use the focused terminal’s repository or ask you to choose one.

## Clean up finished work

> **Ignored files can be deleted.** Save your work, move files you need and stop running processes first. Removing a checkout leaves its tabs open and can leave programs running in a deleted directory.

Choose the command that matches what you want to remove:

| Command palette | In Worktrees | What happens |
| --- | --- | --- |
| **Clean Up Worktrees** | **Clean Up…** | Preview Worktrunk’s cleanup of integrated worktrees and local branches, including branches without checkouts. Choose **Clean Up** to run it. |
| **Remove Worktrees** | **Remove Worktrees…** | Select specific linked checkouts, then choose **Remove Selected**. Worktrunk can remove a clean checkout with unmerged commits and keep its branch. |

The cleanup preview is read-only. Worktrunk checks eligibility again when you confirm, so the final list can differ. For both commands, Worktrunk decides which local branches to delete. Neither command forces removal, bypasses hook approval or deletes remote branches.

An **Open** label means the extension found a tab it opened. It doesn’t check other terminals or apps. Git status can also miss changes to files marked `assume-unchanged` or `skip-worktree`.

## Troubleshooting

- **Creation failed:** Check **Worktrees** before retrying. A hook or Rex operation can fail after Worktrunk creates the checkout. If a hook needs approval, review it in an interactive Worktrunk session.
- **Repository moved:** Choose **Projects → Open Repository…** and enter the new path. The extension won’t redirect a saved project to a different repository at the old path.
- **Worktree opened twice:** The extension reuses only tabs it remembers opening. It doesn’t adopt ordinary terminals or unrelated Rex sessions.

Recent projects and Rex IDs live in `$XDG_STATE_HOME/rex-extensions/worktrees-navigation.json`, defaulting to `~/.local/state/rex-extensions/worktrees-navigation.json`. The extension doesn’t import entries from the old registry.
