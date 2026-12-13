# Annotate for Rex

**Annotate Selection** inserts a Markdown quote and your comment at the cursor. Annotate as many passages as you like, then send one reply when you’re ready.

![A comment entered over selected terminal text in Rex. After Add to Chat, the quote and comment appear together in the agent’s unsent draft.](../../docs/images/annotate.png)

## Install

Use a local [Rex](https://www.superlogical.com/rex/) server on macOS (tested with API revision 37). Annotate uses the built-in `pbpaste` command and needs no extra Lua packages.

Copy the whole `annotate/` directory next to your Rex `init.lua` (normally `~/.config/rex/init.lua`). Add this to `init.lua`:

```lua
require("annotate").setup()

-- Optional shortcut for Annotate Selection
rex.bind("cmd+shift+a", "annotate")
```

Check and reload the config:

```sh
rex config check && rex config reload
```

## Add a comment

1. **Copy a passage** from the agent’s reply. If **Copy on selection** is enabled in Rex, just select the text.
2. In the pane where you’re writing your reply, choose **Annotate Selection** from the command palette or use the shortcut above: <kbd>⌘</kbd> + <kbd>⇧</kbd> + <kbd>A</kbd>.
3. **Check the clipboard preview** in the empty comment field. If you see the wrong passage, cancel and copy again.
4. **Type your comment** and press <kbd>Enter</kbd> (**Add to Chat**). Keep writing, annotate another passage or send your reply.

Press <kbd>Esc</kbd> or leave the comment blank to cancel without changing your draft.

> [!NOTE]
> Keep the agent at its message input while the prompt is open. Annotate pastes into the pane where you opened the prompt. It doesn’t read your draft or check which program is waiting for input.

Annotate requires **bracketed paste** so the application can distinguish pasted line breaks from Enter keystrokes. If it’s off, Annotate inserts nothing.
