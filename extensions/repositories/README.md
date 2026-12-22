# Repositories for Rex

Give each Git repository a persistent Rex session and each worktree its own tab. Use **Repositories** to jump between projects and **Worktrees** to switch tasks within a project.

A worktree is a separate working directory for the same repository. You can leave an agent working on a feature in one tab, start a bug fix in another and switch back without stashing changes or restarting either terminal.

## Install

[Install Repositories](../../README.md#install) for local [Rex](https://www.superlogical.com/rex/) sessions on macOS. You’ll need Git to open repositories and [Worktrunk](https://worktrunk.dev/) to create and remove worktrees.

**Tip:** In Rex settings, assign **⌘O** to **Worktrees** and a second shortcut to **Repositories**. Both commands also work from the command palette.

## Find repositories

Open **Repositories** and type a project name to filter the list. Recent projects appear first. By default, the first search starts in your home folder and goes up to five levels deep.

Select a project to open a terminal in its main checkout. If the project already has a session, Rex takes you back to its active tab.

Cloned, moved or removed a repository? Choose **Refresh** to update the list.

<details>
<summary>Search only your project folders</summary>

Replace the default setup line in `init.lua` with your preferred folders:

```lua
require("rex-extensions.repositories").setup({ roots = { "~/Code", "~/Projects" } })
```

The search skips hidden folders and symlinks and stops at each checkout. Linked worktrees appear under **Worktrees** instead. If you reach the limit of 1,999 repositories, choose narrower search folders.

</details>

By default, **⌘T** opens a fresh shell at the primary checkout root from any tab in a managed local session, including a linked worktree. It leaves the tab that **Worktrees** focuses unchanged. In other sessions, **⌘T** runs Rex’s **New Tab** action. Splits, the **+** button and the menu keep their native behaviour.

To leave **⌘T** unbound by Repositories, add `new_tabs_in_repo = false` to the `setup` options.

## Start a task or switch branches

Open **Worktrees** to see the project’s checkouts, including ones you created outside Rex.

- **Resume work:** Select a worktree to open a tab named after its branch. If the extension already has a tab for that worktree, Rex focuses it instead.
- **Start a task:** Type a branch name like `fix/login` and select it. If the branch does not exist locally, the extension fetches before asking Worktrunk to check out a matching remote-tracking branch or create a new branch.
- **Base for new branches:** The extension uses the default branch of `origin`, or of the only remote if there is no `origin`. It does not pull or advance your local default branch. If fetch fails or the remote default is unknown, you can cancel or use the base shown in the prompt. With no remotes configured, Worktrunk uses its usual default base.

Closing a tab leaves the worktree on disk. You can reopen it later or [remove it when you’re done](#clean-up-finished-work).

## Review a pull request

In **Worktrees**, choose **Pull Requests…** to search the 50 newest open GitHub pull requests, including drafts. Select a pull request to open its existing worktree or create one for the review.

Already have a link? Paste the pull request URL or type `pr:123` in **Worktrees**. For GitLab, use a merge request URL or `mr:123`. Use links for the current repository because Worktrunk looks up the number there.

GitHub reviews need the [GitHub CLI](https://cli.github.com/) (`gh`) signed in. GitLab uses `glab`. You don’t need either for local branches.

## Clean up finished work

> **Save your changes, move any ignored files you want to keep and stop running processes first.** Removing a worktree can delete ignored files. It won’t close tabs or stop programs running there.

Choose a command from the palette:

- **Clean Up Worktrees** previews worktrees and local branches whose changes have been integrated, including branches without a checkout. There is no minimum age, so even a new worktree with no changes from the default branch can appear. Choose **Clean Up** to confirm. Worktrunk checks again before removal, so the final list can change.
- **Remove Worktrees** lets you pick individual worktrees. Choose **Remove Selected** to confirm. Worktrunk handles the selection in one command and can finish deletion in the background. Worktrunk can remove a clean checkout with unmerged commits while keeping its branch.

Both commands try to fetch before showing the picker so Worktrunk can see recent upstream changes. They do not pull or update your checkout. Worktrunk decides which local branches to delete. Neither command deletes remote branches or forces removal. An **Open** label only identifies tabs the extension opened, not other terminals or apps.

## Troubleshooting

- **Rex can’t find a tool?** The Rex server may have a different `PATH` from your terminal. Add trusted, absolute directories to `extra_path` in `init.lua`:

  ```lua
  require("rex-extensions.repositories").setup({
    extra_path = { os.getenv("HOME") .. "/.nix-profile/bin", "/opt/homebrew/bin" },
  })
  ```

  Repositories searches these directories in order before the server’s `PATH`. This also applies to tools Worktrunk starts, such as `gh` and `glab`. It does not change your terminals or other extensions. To select a specific Worktrunk installation, put the directory containing `wt` first in `extra_path`.
- **Worktree creation failed?** Check **Worktrees** before retrying. The checkout may already exist. If a hook needs approval, run `wt config approvals add` in the repository’s terminal. Confirm only if you trust all the commands shown.
- **Wrong repository?** Sessions opened through **Repositories** stay tied to that project even if you change directories. In other sessions, **Worktrees** uses the focused terminal’s repository or asks you to pick one.
