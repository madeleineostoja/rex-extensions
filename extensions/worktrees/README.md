# Worktrees for Rex

Keep a dev server running on one branch while you fix a bug on another. **Worktrees** opens each Git checkout in its own tab and groups the tabs for a repository in one Rex session. You can open existing worktrees or create one without registering the repository first.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) session on macOS. The extension targets Rex API revision 37 and [Worktrunk](https://worktrunk.dev/) 0.83.0.

[Copy the extension and load it in Rex](../../README.md#install).

The Rex server must be able to find `git` on its `PATH`. If it can’t find `wt`, replace the setup line with one that specifies the absolute path to your installation:

```lua
require("worktrees").setup({ wt = os.getenv("HOME") .. "/.nix-profile/bin/wt" })
```

## Switch or create

From a terminal in a Git checkout, choose **Worktrees** in the command palette.

- **Switch checkouts:** Select a worktree, including one created outside Rex. If the extension already has a tab for it, Rex focuses that tab.
- **Start a task:** Enter a branch name such as `fix/login` and select the typed name. If the branch has a checkout, Rex opens it. Otherwise Worktrunk checks out the existing branch or creates a new branch from its default base. To choose another base, use `wt switch` in a terminal.
- **Return to a running terminal:** Use Rex’s **Go to Anything** or **Navigate Back**.

Closing a tab leaves the checkout on disk. To delete it, use [Remove Worktrees](#clean-up-finished-work).

## Switch repositories

Choose **Repositories** to resume a recent repository or **Open…** to enter a local path. Closing a session leaves the repository in the list. When you return, Rex opens its primary checkout.

**Which repository will a command use?** In a session opened by the extension, commands use that repository even if your shell is in another directory. Elsewhere, they use the focused terminal’s repository or ask you to choose one.

## Clean up finished work

> **Ignored files can be deleted.** Save your work, move files you need and stop running processes first. Removing a checkout leaves its tabs open and can leave programs running in a deleted directory.

Choose the command that matches what you want to remove:

| Command palette | What happens |
| --- | --- |
| **Clean Up Worktrees** | Preview Worktrunk’s cleanup of integrated worktrees and local branches, including branches without checkouts. Choose **Clean Up** to run it. |
| **Remove Worktrees** | Select specific linked checkouts, then choose **Remove Selected**. Worktrunk can remove a clean checkout with unmerged commits and keep its branch. |

The cleanup preview is read-only. Worktrunk checks eligibility again when you confirm, so the final list can differ. For both commands, Worktrunk decides which local branches to delete. Neither command forces removal, bypasses hook approval or deletes remote branches.

An **Open** label means the extension found a tab it opened. It doesn’t check other terminals or apps. Git status can also miss changes to files marked `assume-unchanged` or `skip-worktree`.

## Troubleshooting

- **Creation failed:** Check **Worktrees** before retrying. A hook or Rex operation can fail after Worktrunk creates the checkout. If a hook needs approval, review it in an interactive Worktrunk session.
- **Repository moved:** Choose **Repositories → Open…** and enter the new path. The extension won’t redirect a saved entry to a different repository at the old path.
- **Worktree opened twice:** The extension reuses only tabs it remembers opening. It doesn’t adopt ordinary terminals or unrelated Rex sessions.

Recent repositories and Rex IDs live in `$XDG_STATE_HOME/rex-extensions/worktrees-navigation.json`, defaulting to `~/.local/state/rex-extensions/worktrees-navigation.json`. The extension doesn’t import entries from the old registry.
