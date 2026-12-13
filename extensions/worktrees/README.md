# Worktrees for Rex

Register local Git repositories once, then open their checkouts as Rex tabs. Returning to a project or worktree reuses the managed session or tab while Rex still has it. The extension does not run or supervise those terminals.

## Install

This package targets the local macOS Rex server. The tested baseline is Rex API revision 37 and Worktrunk 0.83.0. Put `git` and `wt` on the Rex server's PATH; no Lua dependencies are needed.

Copy this `worktrees/` directory beside your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add:

```lua
require("worktrees").setup()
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

Adding a subdirectory or linked checkout registers its primary repository. Two clones are separate projects. Opening a checkout in a closed project starts the session with that checkout only. Ordinary Rex sessions and tabs are never adopted. Escape cancels pending choices; it does not undo registration already completed.

Worktrunk decides where to create checkouts and runs configured hooks. If hook approval is needed, review it in an interactive Worktrunk terminal and retry. If creation succeeded before a later failure, find the checkout in **Worktrees**; don't create it again. Names reserved as Worktrunk shortcuts cannot be passed literally to checkout creation.

## State and limits

Registrations and managed Rex IDs are stored in `$XDG_STATE_HOME/rex-extensions/worktrees.json` (default `~/.local/state/rex-extensions/worktrees.json`). Rex owns terminal restoration. Stale IDs cannot restore processes Rex no longer has. An unavailable primary checkout is not replaced automatically: use **Projects** to forget the old entry or register the current path.

Remote contexts, bare repositories, removal and managing process lifecycles are out of scope. Operations inspect live Git and Rex state, but Git, another Rex client, or a configured hook can still change it after inspection.
