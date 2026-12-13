# Worktrees for Rex

Register local Git repositories once, then open their checkouts as Rex tabs. Returning to a project or worktree reuses the managed session or tab while Rex still has it. The extension does not run or supervise those terminals.

## Install

This package targets the local macOS Rex server. The tested baseline is Rex API revision 37 and Worktrunk 0.83.0. Put `git` on the Rex server's PATH and install Worktrunk (`wt`); no Lua dependencies are needed.

Copy this `worktrees/` directory beside your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add:

```lua
require("worktrees").setup()
```

By default, Worktrees looks for `wt` on the server’s PATH. If only your shell can find it, replace the `setup()` line with the absolute path to the executable. For example, with Nix:

```lua
require("worktrees").setup({
  wt = os.getenv("HOME") .. "/.nix-profile/bin/wt",
})
```

Check the configuration with `rex config check`, then apply it with `rex config reload`. If you want shortcuts, add bindings such as:

```lua
rex.bind("alt+cmd+p", "projects")
rex.bind("alt+cmd+o", "worktrees")
```

## Palette actions

| Action | Use it to |
| --- | --- |
| **Projects** | Add a project by typing a path or browsing folders. Pick a registered project to open or focus its session. Forget removes only the registration; files and terminals stay. |
| **Worktrees** | Pick a checkout, including one created outside Rex. The current managed session supplies the default project; use **Change Project** to browse another. |
| **New Worktree** | Enter a branch name. An exact checked-out branch opens its tab; an existing branch needs no base. For a new branch, pick a local base. |
| **Remove Worktrees** | Select clean, eligible linked checkouts and confirm their paths. Integrated candidates that meet Worktrunk's age guard are preselected only when Rex can check that they are not open. |

Adding a subdirectory or linked checkout registers its primary repository. Two clones are separate projects. Opening a checkout in a closed project starts the session with that checkout only. Ordinary Rex sessions and tabs are never adopted. Escape cancels pending choices; it does not undo registration already completed.

Worktrunk decides where to create checkouts and runs configured hooks. If hook approval is needed, review it in an interactive Worktrunk terminal and retry. If creation succeeded before a later failure, find the checkout in **Worktrees**; don't create it again. Names reserved as Worktrunk shortcuts cannot be passed literally to checkout creation.

## Review before removing

Removal can discard ignored files. The extension excludes primary, locked, dirty, missing and detached checkouts. It also excludes checkouts with submodules or index flags that can hide changes. Worktrunk's integration tests can recognise equal content and squash merges; integration does not imply a merged PR.

The review explains expected local branch retention. Worktrunk applies its normal policy: delete integrated branches by default, retain unmerged branches and respect configured retention. With layered retention settings the review defers the decision to Worktrunk. Removal never deletes remote branches or runs unrestricted prune. Each confirmed path is checked again before removal; the results report successes, skips and failures separately.

Open terminals start unchecked but can be selected explicitly. Rex reports local pane directories where available, including splits and ordinary tabs. This is not a system-wide process check. Removing a checkout does **not** close its tabs, stop processes or change focus. Shells may be left in a deleted directory, editors may have unsaved buffers, and processes may fail.

## State and limits

Registrations and managed Rex IDs are stored in `$XDG_STATE_HOME/rex-extensions/worktrees.json` (default `~/.local/state/rex-extensions/worktrees.json`). Rex owns terminal restoration. Stale IDs cannot restore processes Rex no longer has. An unavailable primary checkout is not replaced automatically: use **Projects** to forget the old entry or register the current path.

Remote contexts, bare repositories, automatic cleanup, force removal, and managing process lifecycles are out of scope. Operations inspect live Git and Rex state, but Git, another Rex client, or a configured hook can still change it after inspection.
