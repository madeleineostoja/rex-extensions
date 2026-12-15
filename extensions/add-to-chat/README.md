# Add to Chat for Rex

Quote text from an agent’s reply or another app without leaving your chat draft. **Add to Chat** inserts a Markdown quote at the cursor and leaves room for your reply. It doesn’t send the message.

## Install

Use a local [Rex](https://www.superlogical.com/rex/) session on macOS. The extension uses the built-in `pbpaste` command and was tested with Rex API revision 37.

[Copy the extension and load it in Rex](../../README.md#install). For a keyboard shortcut, add the optional binding after setup in `init.lua`:

```lua
require("add-to-chat").setup()
rex.bind("cmd+shift+a", "add_to_chat")
```

If you’re switching from Annotate, replace its setup and binding with the lines above. After Rex reloads successfully, you can remove the old `annotate/` folder.

## Quote a passage

1. Copy the text you want to quote. In Rex, selecting text is enough if **Copy on selection** is on.
2. Focus the terminal where the agent is waiting for input. Place the cursor where you want the quote. The quote starts on the next line.
3. Choose **Add to Chat** from the command palette, or press **⌘⇧A** if you added the shortcut.
4. Type your reply below the quote. Repeat for other passages, then send the draft as usual.

For example, copy the first sentence below, run **Add to Chat**, then type the question:

```markdown
> This would require a database migration.

Can we avoid that for the initial release?
```

## Troubleshooting

- **Wrong passage?** The command reads the clipboard, not the current selection. Delete the quote from your draft, copy the intended text and try again.
- **Nothing inserted?** Copy nonblank text without terminal control characters. Make sure you’re in a local session and the chat input has focus.
- **Bracketed paste disabled?** This terminal mode lets an application treat pasted line breaks as text rather than Enter keystrokes. Add to Chat won’t paste without it. It checks the mode, not which program is running, so make sure the agent is ready for input before you paste.
