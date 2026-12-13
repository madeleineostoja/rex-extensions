# Annotate for Rex

Select a passage in an agent reply and add a comment. Rex inserts the quotation and comment at the cursor in the agent's existing input. Keep writing, annotate another passage, or send the message yourself. There is no separate annotation list.

## Install

Copy this `annotate/` directory beside your Rex `init.lua` (normally `~/.config/rex/init.lua`). This package targets a local macOS Rex server (tested with API revision 37) and uses the system `pbpaste` command. No Lua dependencies are needed.

```lua
require("annotate").setup()

-- Optional shortcut for Annotate Selection.
rex.bind("cmd+shift+a", "annotate")
```

Run `rex config check`, then `rex config reload`.

## Use

1. Select terminal text in the pane where you are composing your reply. With **Copy on selection** enabled in the Rex app, selecting text copies it automatically. Otherwise, copy the selection manually.
2. Invoke **Annotate Selection** from the command palette or with your shortcut. The prompt previews the clipboard text, which may be from an earlier copy if you didn't copy the selection.
3. Type a comment and press Enter (**Add to Chat**). The extension inserts a Markdown blockquote and your comment, with blank lines around them. Escape or a blank comment leaves the input untouched.

The extension doesn't identify agents or read their drafts. Invoke it from the terminal whose input you want to edit, and keep the agent at its message input while the comment prompt is open. The extension checks that bracketed paste is enabled before inserting multiline text and does not send a submit keystroke.
