# Add to Chat for Rex

Highlight the part of your agent’s response you want to discuss and press a shortcut. **Add to Chat** inserts it as a Markdown quote in the message you’re writing, with room for your reply underneath.

```markdown
> We can drop the old column in the same migration.

What happens if we roll back the app after the migration runs?
```

The quote goes at your cursor. You can respond to several passages in one draft without sending anything until you’re ready.

## Install

[Install Add to Chat](../../README.md#install) for local [Rex](https://www.superlogical.com/rex/) sessions on macOS. Then in Rex settings:

- Enable **Copy on selection** so highlighting a passage copies it automatically.
- Assign a keyboard shortcut to **Add to Chat**. Try **⌘A** if you don’t use it for Select All.

## Quote a passage

1. Highlight a passage in your agent’s response. If **Copy on selection** is off, copy it manually.
2. With the agent’s chat input focused, press your shortcut or choose **Add to Chat** from the command palette.
3. Type your reply below the quote. Repeat for any other passages, then send your message as usual.

**Why the clipboard?** Rex doesn’t expose the current selection to extensions, so Add to Chat reads the macOS clipboard. That also means you can copy an error from another terminal or a paragraph from your browser and quote it the same way.

## Troubleshooting

- **Wrong passage?** Copy the text again and run **Add to Chat** before copying anything else.
- **Nothing inserted?** Check that the agent is ready for input and you’ve copied plain text. Add to Chat requires bracketed paste so the app treats line breaks as text rather than Enter keystrokes.

<details>
<summary>Switching from Annotate?</summary>

Replace the old setup call with `require("rex-extensions.add-to-chat").setup()`. Once Rex reloads successfully, you can remove the old `annotate/` folder.

</details>
