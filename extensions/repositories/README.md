# Repositories for Rex

Find your Git repositories, create and switch worktrees, check out pull requests, and clean up finished work from Rex. Each repository gets one session and each checkout gets its own tab, so you can keep a dev server running while you review a pull request in another checkout.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) session on macOS. The extension targets Rex API revision 37 and [Worktrunk](https://worktrunk.dev/) 0.83.0.

[Copy the extension and load it in Rex](../../README.md#install).

The Rex server must be able to find `git` on its `PATH`. If it can’t find `wt`, pass its absolute path as the `wt` option in `setup()`.

## Find repositories

Choose **Repositories** in the command palette. The first invocation searches your home directory, up to five levels below it. Discovery skips hidden directories and symlinks, stops when it reaches a checkout, and does not list linked worktrees separately. To search a narrower area, replace the default root:

```lua
require("repositories").setup({ roots = { "~/Code", "~/Osta" } })
```

By default, **⌘T** opens a fresh shell at the primary checkout root from any tab in a managed local session, including a linked worktree. It leaves the tab that **Worktrees** focuses unchanged. In other sessions, **⌘T** runs Rex’s **New Tab** action. Splits, the **+** button and the menu keep their native behaviour.

To leave **⌘T** unbound by Repositories, add `new_tabs_in_repo = false` to the `setup` options.

The picker uses the saved inventory. Choose **Refresh** after cloning, moving or removing repositories. Large inventories show at most 1,999 repositories; use narrower roots if needed.

Choose a repository to resume its session or open its primary checkout. In a session opened by the extension, commands use that repository even if your shell is in another directory. Elsewhere, they use the focused terminal's repository, even if it hasn't been discovered, or ask you to choose one.

## Switch or create

From a terminal in a Git checkout, choose **Worktrees** in the command palette.

- **Switch checkouts:** Select a worktree, including one created outside Rex. If the extension already has a tab for it, Rex focuses that tab.
- **Start a task:** Enter a branch name such as `fix/login` and select the typed name. If the branch has a checkout, Rex opens it. Otherwise Worktrunk checks out the existing branch or creates a new branch from its default base. To choose another base, use `wt switch` in a terminal.
- **Return to a running terminal:** Use Rex’s **Go to Anything** or **Navigate Back**.

Closing a tab leaves the checkout on disk. To delete it, use [Remove Worktrees](#clean-up-finished-work).

## Open a pull request in a worktree

In **Worktrees**, enter `pr:123` or paste a GitHub pull request URL and select the typed text. Use links for the current repository: Worktrunk resolves the number using that repository's remote configuration. Worktrunk also accepts GitLab `mr:123` references and merge request URLs.

To browse instead, choose **Pull Requests…**. Rex lists the 50 newest open GitHub pull requests, including drafts, and filters that list as you type. Select a result to open or reuse its worktree.

GitHub operations require a signed-in [GitHub CLI](https://cli.github.com/) (`gh`) on the Rex server's `PATH`. GitLab checkout uses `glab` through Worktrunk. Local operations do not need either CLI.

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
- **Repository moved:** Choose **Refresh** in **Repositories**. If the new location is outside the search, update your configured roots.
- **Worktree opened twice:** The extension reuses only tabs it remembers opening. It doesn’t adopt ordinary terminals or unrelated Rex sessions.

The discovery inventory, recent repositories and Rex IDs live in `$XDG_STATE_HOME/rex-extensions/worktrees-navigation.json`, defaulting to `~/.local/state/rex-extensions/worktrees-navigation.json`.
