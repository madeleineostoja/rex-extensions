# Worktrees for Rex

Register local Git repositories and open their primary checkouts in Rex. Returning to a project reuses its managed session without changing the active tab or pane.

## Install

This package targets the local macOS Rex server. The tested baseline is Rex API revision 37. Put `git` on the Rex server's PATH; no Lua dependencies are needed.

Copy this `worktrees/` directory beside your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add:

```lua
require("worktrees").setup()
```

Check the configuration with `rex config check`, then apply it with `rex config reload`. If you want shortcuts, add bindings such as:

```lua
rex.bind("alt+cmd+p", "projects")
```

## Palette actions

| Action | Use it to |
| --- | --- |
| **Projects** | Add a project by typing a path or browsing folders. Pick a registered project to open or focus its session. Forget removes only the registration; files and terminals stay. |

Adding a subdirectory or linked checkout registers its primary repository. Two clones are separate projects. Ordinary Rex sessions are never adopted. Escape cancels pending choices; it does not undo registration already completed.

## State and limits

Registrations and managed Rex IDs are stored in `$XDG_STATE_HOME/rex-extensions/worktrees.json` (default `~/.local/state/rex-extensions/worktrees.json`). Rex owns terminal restoration. Stale IDs cannot restore processes Rex no longer has. An unavailable primary checkout is not replaced automatically: use **Projects** to forget the old entry or register the current path.

Remote contexts and bare repositories are out of scope.
