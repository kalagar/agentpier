# Plan: bring sessions back after a restart

2026-12-26. Covers part of E03 (History and resume). No code written yet.
Checked against Claude Code 2.1.358 and codex-cli 0.180.0.

## Result

Open AgentPier and the sidebar looks as you left it: same sessions, names, projects and
order. Click one to read the conversation. Send a message to continue it.

No agent starts, and no plan usage happens, until you send something.

## What comes back

| | Comes back? |
|---|---|
| Sessions open when you quit, including ended ones | Yes |
| Their conversations, tool cards included | Yes |
| Selected session, account, model, effort | Yes |
| Sessions you closed yourself | No |
| Unsent drafts | No. Saving them would store prompt text; quitting already warns |
| A turn or approval in progress at quit | No. The conversation continues from what was saved |
| Terminal panel shells and sign-in sessions | No |

Browsing every past session is a separate, later step. It would use the same reading code.

## Where it is saved

A new file, `~/.config/session-composer/sessions.json`, holding references only:

```json
{ "version": 1, "selected": "<session id>",
  "sessions": [{ "id": "<session id>", "agent": "claude-work",
                 "project": "/path", "model": null, "effort": null }] }
```

- No prompts, replies or names. Conversations stay in Claude's and Codex's own files.
- Written whenever a session starts, closes or is selected, so it also survives a crash.
- AgentPier only reads the agents' files. It never edits or deletes them.

## How each agent works

| | Claude | Codex |
|---|---|---|
| Know the ID | Choose it at start with `--session-id` | `thread.started`, already captured |
| Continue | `claude -p --resume <id>` | `codex exec resume <id>`, already used between turns |
| Name | Saved title, else first message | Thread `name`, else `preview` |
| Past messages | Read `<account home>/projects/*/<id>.jsonl` | `thread/read` on `codex app-server` |
| Risk | **Higher.** The docs call this format internal; it can change in any release | Lower. A defined interface, tested here on two saved sessions |

Claude's supported way to read messages is its TypeScript or Python SDK. That would add a
Node or Python dependency to a Swift app, so I recommend reading the file, with a fallback:
if it can't be read, the session still opens and continues, with the note "Earlier
messages can't be shown."

## Changes

1. **`SessionStore`**: save and load the reference file.
2. **`DeferredChat`**: accept past messages. It already waits for the first message before
   starting an agent, which is the behaviour restored sessions need.
3. **`ClaudeChat`**: accept a session ID, new or resumed. Reuse its message handling to
   read the saved file, skipping subagent and internal entries.
4. **`CodexChat`**: start from an existing thread ID.
5. **`CodexProvider`**: reuse its `app-server` client for `thread/read`.
6. **Parser check**: one small runnable check using made-up lines for both formats.

Build Codex first, since it is the safer path, then Claude. Merge only when both work,
because the two agents must stay equal.

## Edge cases

- **Conversation deleted.** Claude removes old transcripts, after 30 days by default. Show
  "This conversation is no longer available" and offer to close the session.
- **Project folder moved or deleted.** Show the conversation, block sending, say why.
- **Very long conversations.** The largest Claude file here is 28 MB. Read in the background
  and show the latest 200 items.
- **Same session open in a terminal.** Both would write to one conversation. AgentPier can't
  detect this reliably, so it is a known limit.
- **Rewound Claude conversations.** Abandoned branches may appear. Fix only if it bothers you.

## To confirm while building

- `claude -p --resume` keeps the same ID. The docs imply it. Save the ID Claude reports
  back, so either answer works.
- Whether resuming keeps the model. Pass model and effort again regardless.
- Codex marks full-history reads as deprecated for some threads and suggests
  `thread/turns/list`. Use it if `thread/read` comes back incomplete.

These need a few short real messages, which use a little of your plan.

## Done when

- Quit with one Claude and one Codex session open: both return, readable, in order.
- Force-quit the app: the same.
- A follow-up in each shows the agent remembers the earlier conversation.
- `sessions.json` contains no message text.
- A missing or unreadable conversation shows its message and never crashes the app.

## Decisions

1. **Full conversations or only the list?** Full, recommended. A list that opens empty
   chats would feel broken.
2. **Reopen automatically or ask?** Automatically, recommended. Nothing runs until you send.
