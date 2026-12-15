# Add to Chat for Rex

**Add to Chat** inserts copied text as a Markdown quote at the cursor. It leaves the draft open so you can reply below the quote, add more passages or edit before sending.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) server on macOS (tested with API revision 37). Add to Chat uses the built-in `pbpaste` command and needs no extra Lua packages.

Copy the whole `add-to-chat/` directory next to your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add this to `init.lua`:

```lua
require("add-to-chat").setup()

-- Optional shortcut
rex.bind("cmd+shift+a", "add_to_chat")
```

If you used Annotate, replace its setup line and shortcut binding with the ones above. You can then remove the old `annotate/` directory from your Rex config directory.

Check and reload the config:

```sh
rex config check && rex config reload
```

## Quote a passage

1. **Copy a passage** from the agent’s reply. If **Copy on selection** is enabled in Rex, highlighting the text copies it for you.
2. With the agent ready for input, choose **Add to Chat** from the command palette or press <kbd>⌘</kbd> + <kbd>⇧</kbd> + <kbd>A</kbd> if you set up the shortcut.
3. Type below the quote in your draft. Repeat to add more passages, then send your reply normally.

For example, after inserting a quote and typing a reply:

```markdown
> This would require a database migration.

Can we avoid that for the initial release?
```

Add to Chat uses whatever is on the clipboard, not necessarily what is highlighted. If the wrong passage appears, edit the draft or remove the quote and copy the passage again. You can also copy text from another app and quote it in Rex.

Add to Chat pastes into the originating terminal. It does not check which program is waiting for input. It requires **bracketed paste** so the application can distinguish pasted line breaks from Enter keystrokes. If it’s off, Add to Chat inserts nothing.
