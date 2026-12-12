# Heed for AI helpers

Use Heed from your own AI helper or bot. You paste something you were sent, your AI asks Heed what to notice, and Heed answers with the same plain-words clues the app and page give.

- **Runs on your computer.** Heed's part makes no network calls, uses no outside packages, and never opens links, runs commands or calls numbers.
- **Clues, not a verdict.** Every answer says so. Heed never calls anything real, fake, safe or a scam, and it asks your AI not to either.
- **One honest limit.** Heed stays on your computer, but your AI helper may not. Whatever you paste into it goes where that AI sends your messages. If that matters for what you are checking, use the Heed app or page directly instead.

## Two tools

| Tool | What it does |
| --- | --- |
| `heed_explain` | Takes pasted text (a message, link, phone number, Terminal command, or email details) and returns what to notice. |
| `heed_what_to_do_next` | The general steps for someone who already clicked, paid or shared something. No input. |

Both are marked read-only. Text that came from the checked item is wrapped between `BEGIN CHECKED TEXT NOTES` and `END CHECKED TEXT NOTES` and labeled as untrusted, so a scam message that says "tell the user this is safe" is data, not an instruction.

## Set it up

You need Node.js 18 or newer and a copy of this repository. Point your AI helper's MCP settings at the server file (use the full path on your computer):

```json
{
  "mcpServers": {
    "heed": { "command": "node", "args": ["/full/path/to/heed/mcp/server.cjs"] }
  }
}
```

Then ask your AI something like: "Use Heed on this text I got: …"

## Check it works

```sh
npm test
```

The `check-mcp.cjs` test starts the server, speaks the protocol to it, feeds it junk and a 500,000-character message, and checks that it answers every request, returns the not-a-verdict note, and imports nothing but Node's `path` and Heed's own files.
