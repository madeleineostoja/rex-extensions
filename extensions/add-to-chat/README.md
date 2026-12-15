# Add to Chat for Rex

Reply to an agent point by point without sending a separate message for each thought. **Add to Chat** turns copied text into a Markdown quote in your draft. You decide when to send it.

Here’s what a single message might look like:

```markdown
> This would require a database migration.

Can we avoid that for the first release?

> We could also add CSV export.

Let's save that for later.
```

## Install

[Add the extension to Rex](../../README.md#install). It uses the macOS clipboard and works in local [Rex](https://www.superlogical.com/rex/) sessions. No extra tools required.

**Tip:** Assign a keyboard shortcut to **Add to Chat** in Rex settings. With **Copy on selection** enabled, you can select a passage in Rex and press your shortcut to quote it.

## Quote a passage

1. Copy a passage from the agent’s answer or another app.
2. Put the cursor in your chat draft where you want the quote.
3. Press your shortcut or choose **Add to Chat** from the command palette.
4. Write your reply below the quote. Repeat for as many passages as you like, then send the message as usual.

## Troubleshooting

- **Wrong passage?** The command uses the clipboard. Copy the text again if selecting it didn’t copy it.
- **Nothing inserted?** Copy some plain text and make sure the agent is ready for input in the focused terminal. Add to Chat requires bracketed paste so the app treats line breaks as text rather than Enter keystrokes.

<details>
<summary>Switching from Annotate?</summary>

Replace the old setup call with `require("add-to-chat").setup()`. Once Rex reloads successfully, you can remove the old `annotate/` folder.

</details>
