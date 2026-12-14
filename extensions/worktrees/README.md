# Worktrees for Rex

Open **Worktrees** from a terminal in a Git repository. Pick a checkout to open it, or enter a branch name to start a new task. You don't need to add the repository first.

```text
storefront             Rex session
├── main               Tab · dev server
├── fix/login          Tab · bug fix
└── feat/search        Tab · feature work
```

Each repository you open through the extension has a Rex session, and each checkout gets a tab. You can still open ordinary tabs and splits, or use Rex sessions for unrelated work.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) server on macOS with `git` and [Worktrunk](https://worktrunk.dev/) (`wt`). Targets Rex API revision 37 and Worktrunk 0.83.0. No extra Lua packages are needed.

Copy `worktrees/` next to your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add:

```lua
require("worktrees").setup()

rex.bind("alt+cmd+o", "worktrees")
rex.bind("alt+cmd+p", "projects")
```

If the Rex server can't find `wt` on its `PATH`, pass an absolute path to `setup`, for example `setup({ wt = os.getenv("HOME") .. "/.nix-profile/bin/wt" })`. Then run `rex config check && rex config reload`.

## Switch or create

- **Worktrees** lists checkouts in the current repository, including those created outside Rex. An open tab is reused. If you have two open worktrees, the previous one comes first: press the shortcut and Enter to switch back. The extension tracks switches it performs, not all native Rex navigation.
- **New Worktree** goes directly to the name prompt. You can also submit a branch name from **Worktrees**. If the branch already has a checkout, Rex opens it. Otherwise Worktrunk checks it out or creates a new branch from its default base. For a different base, use `wt switch` in a terminal.
- **Other Projects…** changes which repository you're browsing without switching sessions. Only opening a checkout changes focus.
- **Projects** opens a recent repository or accepts a path via **Open Repository…**. It resumes a live session as you left it, or opens its primary checkout if the session closed. Opening a checkout in **Worktrees** can start the session with just that tab.

Inside a project session, the Worktrees actions use that repository even if a new shell starts in your home directory. Outside a project session they use the focused terminal's repository, or ask which repository to use. Closing a tab does not remove a checkout. Closing a session does not remove it from Projects.

## Clean up finished work

> **Ignored files can be lost.** Worktrunk can remove a checkout that's open in Rex. Tabs stay open and programs may be left running in a deleted directory. Save your work and move files you need before removing a checkout.

- **Clean Up…** previews Worktrunk's expected cleanup of integrated worktrees and local branches, including branches without checkouts. You can't change the cleanup set here. Choose **Clean Up** to run Worktrunk's normal prune. It checks eligibility again, so what it removes can differ from the preview.
- **Remove Worktrees…** lets you select specific linked checkouts and choose **Remove Selected**. Worktrunk can remove a clean checkout with unmerged commits and keep its branch. Worktrunk decides whether to delete the local branch.

These actions use Worktrunk's normal protections and hook approval rules. They do not force removal, kill processes, or delete remote branches. Git status cannot see every change, including files hidden by `assume-unchanged` or `skip-worktree`. An **Open** label means the extension found its own live tab for the checkout; it doesn't check other terminals or apps.

## Troubleshooting

- **Creation failed:** Check Worktrees before retrying. Worktrunk may have created the checkout before a hook or Rex operation failed. If approval is required, review the hook in an interactive Worktrunk terminal.
- **Repository moved:** Use **Open Repository…** with its new path. The extension does not silently redirect a saved repository to whatever is now at its old path.
- **Worktree opens twice:** Worktrees reuses tabs it remembers opening. It doesn't adopt unrelated sessions or ordinary terminals. Recents and Rex IDs are stored in `$XDG_STATE_HOME/rex-extensions/worktrees-navigation.json` (default `~/.local/state/rex-extensions/worktrees-navigation.json`). Old registry entries are not imported.
