# Worktrees for Rex

Keep your dev server running on `main` while you fix a bug in another tab. Each Git worktree has its own checkout, so you can switch tasks without stashing changes.

![Rex’s project picker, worktree list and prompt for naming a new worktree.](../../docs/images/worktrees.png)

Register a repository once. When you return to a checkout, Worktrees focuses its tab if it’s still open.

[Install](#install) · [Open your first worktree](#open-your-first-worktree) · [Remove worktrees](#remove-worktrees) · [Troubleshooting](#troubleshooting)

## Install

Use a local [Rex](https://www.superlogical.com/rex/) server on macOS with `git` on the **server’s PATH** and [Worktrunk](https://worktrunk.dev/) (`wt`) installed. Tested with Rex API revision 37 and Worktrunk 0.83.0. No extra Lua packages are needed.

Copy the whole `worktrees/` directory next to your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add this to `init.lua`:

```lua
require("worktrees").setup()

-- Optional shortcuts for Projects and Worktrees
rex.bind("alt+cmd+p", "projects")
rex.bind("alt+cmd+o", "worktrees")
```

By default, Worktrees looks for `wt` on the server’s PATH. If only your shell can find it, replace the `setup()` line with the absolute path to the executable. For example, with Nix:

```lua
require("worktrees").setup({
  wt = os.getenv("HOME") .. "/.nix-profile/bin/wt",
})
```

Check and reload the config:

```sh
rex config check && rex config reload
```

## Open your first worktree

This example starts with a repository on `main`. Open the Rex command palette for each step:

1. **Projects → Add Project** — enter a repository path or browse to it and choose **Register this folder**. Rex opens a session at the primary checkout.
2. **New Worktree** — confirm the project, enter a new branch name like `fix/login` and pick a local base branch such as `main`. Worktrunk creates the checkout and Rex opens it in a new tab.
3. **Worktrees** — pick `main` to return to the original tab. Pick `fix/login` again to go back to the fix.

**Worktrees** also lists checkouts created outside Rex. Use **Change Project** to switch from the current session’s project to another repository.

> [!TIP]
> Type a branch name directly into **Worktrees** to open its checkout. For a local branch without a checkout, choose **Create Worktree**. Only a new branch needs a base.

### How projects and tabs work

```text
shop                 Rex session
├── main             Tab · dev server
├── fix/login        Tab · bug fix
└── docs             Tab · documentation
```

**Projects** returns you to the session as you left it. If the session is closed, **Projects** opens the primary checkout. Choosing a checkout in **Worktrees** instead starts the session with just that tab.

Worktrees only reuses sessions and tabs it created. Rex handles terminal restoration. Worktrees can’t restart lost processes.

Registering a subdirectory or linked checkout registers the primary repository. Separate clones count as separate projects. To undo a registration, choose **Projects → Forget Project**. This leaves files and terminals alone. <kbd>Esc</kbd> only cancels the current prompt.

## Remove worktrees

> [!WARNING]
> **Removal can delete ignored files even in a clean checkout.** Save your work, move any files you want to keep and stop processes using the directory. Removal leaves tabs open and programs running, even if their working directory is gone.

1. Open **Remove Worktrees**, confirm the project and select the checkouts to remove.
2. Choose **Review selected**. Check each path and the expected outcome for its local branch. Select a path to read its full warning without removing anything.
3. Confirm the removal. Worktrees checks each path again and reports what it removed, skipped or couldn’t remove.

### How to read the review

| What you see | What it means |
| --- | --- |
| **Integrated** | Worktrunk recognises the changes, including squash merges or matching content. This doesn’t mean a pull request was merged. |
| **Unmerged** | Worktrunk hasn’t identified the changes as integrated. By default, it keeps the local branch. |
| **Open in Rex** | Rex found a tab or terminal using the checkout. It starts unchecked. |
| **Open status unknown** | Rex couldn’t check every terminal. The checkout starts unchecked. |

Worktrees only preselects integrated checkouts that pass Worktrunk’s age check and appear closed in Rex. You can select an open checkout yourself. Rex checks local panes, including splits and ordinary tabs, but not every process on your Mac.

**What happens to branches?** By default, Worktrunk deletes integrated local branches and keeps unmerged ones. Your retention settings take precedence. If settings overlap, the review may not predict the outcome. Remote branches are never deleted.

**Why is a checkout missing from the removal list?** Only clean, linked checkouts are eligible. Worktrees excludes the primary checkout, the default branch, locked or missing checkouts, detached HEADs, and checkouts with submodules or Git index flags that can hide changes.

There’s no automatic cleanup, force removal or unrestricted prune. Git, hooks or another Rex client can still change a checkout after the final check.

## Troubleshooting

- **Creation failed.** Check **Worktrees** before retrying. Worktrunk chooses the checkout path and runs your hooks. The checkout may exist even if a hook failed or Rex couldn’t open the tab. If a hook needs approval, review it in an interactive Worktrunk terminal.
- **Branch name rejected.** Worktrunk reserves shortcut names such as `@`. Choose another name or open an existing checkout from **Worktrees**.
- **Project moved.** Worktrees won’t substitute another path for an unavailable primary checkout. Forget the old entry in **Projects** and register the new path.
- **Can’t register a repository?** Choose a local checkout. Bare repositories and remote Rex sessions aren’t supported.

### Where is project data stored?

Worktrees saves registrations and Rex session and tab IDs in `$XDG_STATE_HOME/rex-extensions/worktrees.json` (default: `~/.local/state/rex-extensions/worktrees.json`).
