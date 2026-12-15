# Repositories for Rex

Review a pull request without putting your own changes aside. **Repositories** gives each Git repository a Rex session and each worktree its own tab. A worktree is a separate checkout, so you can switch branches by switching tabs and leave your dev server running.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) session on macOS with Git and [Worktrunk](https://worktrunk.dev/) installed. Then [add the extension to Rex](../../README.md#install).

**Tip:** Assign keyboard shortcuts to **Repositories** and **Worktrees** in Rex settings. Use the first to switch projects and the second to switch branches within a project.

## Find repositories

Choose **Repositories** from the command palette. Rex searches your home folder the first time. Pick a repository to open it or return to its session.

Cloned, moved or removed a repository? Choose **Refresh** to update the list.

<details>
<summary>Search only your project folders</summary>

Replace the default setup line in `init.lua` with your preferred folders:

```lua
require("repositories").setup({ roots = { "~/Code", "~/Projects" } })
```

The search goes five levels deep, skips hidden folders and symlinks, and stops at each checkout. Linked worktrees appear under **Worktrees** instead. If you reach the limit of 1,999 repositories, choose narrower search folders.

</details>

## Start a task or switch branches

Open **Worktrees** from the command palette in your project.

- **Start a task:** Type a branch name like `fix/login` and select it. Worktrunk checks out the branch if it exists or creates it from the default base.
- **Resume work:** Pick an existing worktree, even one you created outside Rex. If the extension already opened a tab for it, Rex takes you back there.

Closing a tab leaves the worktree on disk. You can reopen it later or [remove it when you’re done](#clean-up-finished-work).

## Review a pull request

In **Worktrees**, choose **Pull Requests…** to search the 50 newest open GitHub pull requests, including drafts. Select one to open its worktree.

Already have a link? Paste the pull request URL or type `pr:123` in **Worktrees**. For GitLab, use a merge request URL or `mr:123`. Use links for the current repository because Worktrunk looks up the number there.

GitHub reviews need the [GitHub CLI](https://cli.github.com/) (`gh`) signed in. GitLab uses `glab`. You don’t need either for local branches.

## Clean up finished work

> **Save your changes, move any ignored files you want to keep and stop running processes first.** Removing a worktree can delete ignored files. It won’t close tabs or stop programs running there.

Choose a command from the palette:

- **Clean Up Worktrees** previews worktrees and local branches whose changes have been integrated, including branches without a checkout. Choose **Clean Up** to confirm. Worktrunk checks again before removal, so the final list can change.
- **Remove Worktrees** lets you pick individual worktrees. Choose **Remove Selected** to confirm. Worktrunk can remove a clean checkout with unmerged commits while keeping its branch.

Worktrunk decides which local branches to delete. Neither command deletes remote branches or forces removal. An **Open** label only identifies tabs the extension opened, not other terminals or apps.

## Troubleshooting

- **Rex can’t find a tool?** Make sure the Rex server can find Git and any required CLIs on its `PATH`. For Worktrunk, you can specify the full path: `require("repositories").setup({ wt = "/path/to/wt" })`.
- **Worktree creation failed?** Check **Worktrees** before retrying. The checkout may already exist. If a hook needs approval, review it in an interactive Worktrunk session.
- **Wrong repository?** Sessions opened through **Repositories** stay tied to that project even if you change directories. In other sessions, **Worktrees** uses the focused terminal’s repository or asks you to pick one.
