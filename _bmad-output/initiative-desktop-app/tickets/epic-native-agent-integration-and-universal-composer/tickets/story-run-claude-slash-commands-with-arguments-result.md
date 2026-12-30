---
title: "Run Claude slash commands with arguments"
ticket: 2
status: built
interactive: true
review: "medium"
baseline_revision: "2b8658596168e2c727b3fffd5df63e94ece9c89a"
---

# Run Claude slash commands with arguments: result

A Claude chat sends a slash command once, with its arguments. A terminal-only command is held back with a hint. A command that Claude refuses comes back to the message field with its attachments.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier/Workspace`. "Self-check" is `cd composer && swift run AgentPier --self-check` (exit 0, "Self-check passed."); the new cases are in `SelfCheck/SelfCheckSlash.swift`. "Real Claude" is Claude Code 2.1.358 driven by `ClaudeChat` in an empty temporary home without a sign-in, through a temporary hook that was removed.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E09-REQ-04 list, plugin names | Suggestions.swift (`claude`) | Self-check; real Claude | `/team:review` is listed |
| E09-REQ-04 terminal-only not listed | Claude's own `initialize` reply | Real Claude | 46 commands, no `/vim` |
| E09-REQ-05 send once | ClaudeChat.swift:242 | Self-check, captured input | One user message with all arguments |
| E09-REQ-05 command first | ClaudeChat.swift:242 | Self-check with an image and a file | The first text block starts with the command. With real Claude: NOT VERIFIED |
| E09-REQ-05 local reply | ClaudeChat.swift | Self-check; real Claude `/cost` | One reply |
| E09-REQ-05 streamed reply | ClaudeChat.swift | Self-check | One reply. With real Claude: NOT VERIFIED |
| E09-REQ-05 rejected, text kept | ClaudeChat.swift:283 | Self-check; real Claude `/vim` | Claude's reason shows; text is back; one send |
| E09-REQ-05 two commands before the first turn | ClaudeChat.swift:540 | Self-check | The refused second command is back. The check timed out without the fix |
| E09-REQ-05 unknown name | ClaudeCommands.swift:34 | Self-check | `/nonexistent-cmd abc` goes as typed |
| E09-REQ-06 terminal hint | ClaudeCommands.swift:34, ClaudeChat.swift:236 | Self-check; real Claude | First and later messages are held back with the hint |
| E09-REQ-06 no side effects | ClaudeChat.swift:236 | Self-check | No message is sent; no permission request is made |
| E09-REQ-06 plain text | ClaudeCommands.swift:14 | Self-check | `/Users/me/a.txt` and `$5` go unchanged |
| OKR-1 | as above | Self-check | Supports the outcome; the daily tally measures it |
| INV-1 | no preference write added | Code reading | An unanswered command can be in `drafts.json`, like other unsent text |
| INV-2, INV-3 | no login or settings access added | Code reading | Unchanged |
| INV-4, INV-7 | ClaudeChat.swift:242 | Self-check (existing restore cases) | Pass. A forced quit during a command: NOT VERIFIED |
| INV-5 | WorkspaceController.swift | `./install.sh --yes --home "$(mktemp -d)"`; `composer/scripts/build.sh --no-install` | Exit 0; bundle built |
| INV-6 | ClaudeCommands.swift:34 | Self-check | The list of the chat's account and folder is used |
| Story "Verify" line | | Scratch app, one real project command | NOT VERIFIED: needs a signed-in account and a model call |

Four deliberate faults in the code each made the new checks fail.

## Rulings

- Ruling: a name in Claude's list is never held back - a project's `/status` or `/vim` replaces the built-in (seen with real Claude) - none expected.
- Ruling: the list is not filtered - Claude's reply already omits terminal-only commands - a later Claude version could list one, and it would be shown.
- Ruling: the recorded terminal-only names are the 25 that 2.1.358 refused - `/login` and `/logout` were not run, to leave logins alone - they are sent, and a refusal returns the text.
- Ruling: without a list, a terminal-only name is sent and Claude answers - a custom command is never blocked by mistake - one refused send.
- Ruling: a command that ends in an error before any reply returns to the message field, like a message with attachments - E09-REQ-05 keeps the text.

## Review

- Level: medium, one fresh reviewer. No confirmed defects.
- Its open point, a refused command sent during a turn: real Claude gives each command its own turn. Following that path showed the "two commands before the first turn" gap, now fixed. That fix was not reviewed again.
- Coverage gaps: the rows marked NOT VERIFIED. A command sent after an ordinary message, before Claude starts the first turn, can still lose its automatic return; the message and reason stay in the chat.
