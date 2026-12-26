---
id: 1
type: story
title: "Less typing in every chat"
parent: epic-smart-input
covers: ["E04-REQ-04", "E04-REQ-05", "E04-REQ-06", "E04-REQ-07"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-5", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-smart-input/epic-smart-input.md"]
after: ["1.4", "2.1"]
refined: true
hitl: false
risk: medium
---

# Less typing in every chat

## Description

Mansour presses ↑ in an empty message box and gets the last message back, to change it and send it again. It works the same in Claude and Codex tabs.

- **↑ and ↓** go through the messages Mansour sent in this conversation, like in a terminal. After the newest one, ↓ gives the empty box back.
- **Own text is safe:** as soon as Mansour typed or changed something, the arrows only move the cursor.
- **Restored chats** work too: the messages come from the conversation shown in the tab. AgentPier keeps no list of its own.
- **Nothing is sent** until Mansour presses Return.

Suggestions from Codex are not part of this story. Codex does not offer them yet; they wait in "Codex suggests a reply".

## Requirements

- **E04-REQ-04 — Recall:** WHEN Mansour presses ↑ in an empty input, AgentPier shall place their last message of that conversation in the input.
- **E04-REQ-05 — Move through messages:** WHILE a recalled message is unchanged, ↑ and ↓ shall move to the message before or after it.
- **E04-REQ-06 — Back to empty:** WHEN Mansour presses ↓ on the newest recalled message, AgentPier shall empty the input.
- **E04-REQ-07 — Own text is safe:** IF the input holds text that Mansour typed or changed, THEN ↑ and ↓ shall only move the cursor.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working), `INV-7` (Resume waits for you)
- Must not change: Return, ⌥Return, Tab, Esc and the arrow keys in the command menu.
- Must not change: suggestions in Claude tabs, from "Suggested replies".
- Out: messages of other conversations, and recall in the cmux launcher.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E04-REQ-04 | In a Claude and in a Codex tab, send three messages, then press ↑ in the empty input | The third message is in the input, with the cursor at its end. Nothing is sent | By hand in the app |
| E04-REQ-04, restored chat | Reopen AgentPier and press ↑ in a restored Claude and Codex tab | The last message of that conversation, as Mansour typed it | By hand in the app |
| E04-REQ-04, own messages only | A saved conversation with commands, tool results, subagents and texts the agent added itself | Only Mansour's messages are recalled. A typed command such as `/cost` is one of them | Self-check |
| E04-REQ-04, several lines | Recall a message with line breaks, code and an emoji | It is the same, character for character | Self-check |
| E04-REQ-04, no message yet | Press ↑ in a new tab before the first message | Nothing happens | By hand in the app |
| E04-REQ-04, other tabs | Send different messages in two tabs, then press ↑ in each | Each tab recalls its own messages only | By hand in the app |
| E04-REQ-04, while working | Press ↑ while the agent works, then Return | The recalled message is sent as any other message at that time, and the agent goes on | By hand in the app |
| E04-REQ-04, message not sent | Send a message that is refused, such as in a missing folder, then empty the input and press ↑ | The refused message is not recalled as a sent one; the last sent one shows | Self-check |
| E04-REQ-04, with a suggestion | Press ↑ while a grey suggestion of Claude shows | The last message is in the input; the suggestion is gone and does not come back | By hand in the app |
| E04-REQ-05 | Press ↑ three times, then ↓ twice | One message further back each time, then forward again, in the right order | By hand in the app |
| E04-REQ-05, oldest | Press ↑ more often than there are messages | It stays at the oldest one | Self-check |
| E04-REQ-05, several lines | Recall a message of five lines and press ↑ again | The message before it shows; the cursor does not go up line by line | By hand in the app |
| E04-REQ-05, same text twice | Send the same text twice, then another one, and go back | No message is skipped, and ↓ comes back the same way | Self-check |
| E04-REQ-05, cursor moved | Recall a message, press ← a few times, then ↑ | The message is unchanged, so the one before it shows | By hand in the app |
| E04-REQ-05, new message meanwhile | Recall a message, switch to another tab and back, then press ↑ and ↓ | The recall goes on where it was | By hand in the app |
| E04-REQ-06 | Recall the newest message and press ↓ | The input is empty and shows the normal placeholder; another ↓ does nothing | By hand in the app |
| E04-REQ-06, start again | Go back three messages, forward to the empty input, then press ↑ | The newest message shows, not the third | Self-check |
| E04-REQ-07 | Type two lines and press ↑ and ↓ several times | The cursor moves; the text stays | By hand in the app |
| E04-REQ-07, changed | Recall a message, change one letter, then press ↑ and ↓ | The cursor moves; the changed text stays | By hand in the app |
| E04-REQ-07, changed and changed back | Recall a message, add a letter, delete it again, then press ↑ | It counts as Mansour's own text, and the cursor moves | Self-check |
| E04-REQ-07, only spaces | Type a space and press ↑ | The space stays, and nothing is recalled | Self-check |
| E04-REQ-07, undo | Recall a message and press ⌘Z | The input is as it was before the recall | By hand in the app |
| E04-REQ-07, unsent text comes back | Close AgentPier with a half-written text, reopen, and press ↑ | The text stays | By hand in the app |
| Other keys | Recall a message and use ⇧↑, ⌥↑ and ⌘↑ | They select or move as in any Mac text field; no other message shows | By hand in the app |
| Command menu | Type `/` and press ↑ and ↓; then recall a message that begins with `/` | The arrows move in the menu. For the recalled message no menu opens, and ↑ goes further back | By hand in the app |
| Input method | Choose an accent from the menu that a long press of the letter e opens, using ↑ and ↓ | Nothing is recalled | By hand in the app |
| Long conversation | Press and hold ↑ in a conversation with hundreds of messages | The messages follow quickly, and at the oldest one that the chat shows it stops | By hand in the app |
| VoiceOver | Press ↑ and ↓ with VoiceOver on | It reads the recalled message | By hand in the app |
| INV-1 | Recall a message without changing it and quit. Search `preferences.json` in `~/.config/session-composer/` for its text | No match | By hand |
| INV-7 | Recall a message in a restored tab and wait one minute | No agent starts, and nothing is sent before Return | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. In the launcher ↑ and ↓ only move the cursor, as before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: In a Claude and a Codex tab, press the up arrow twice, edit the message and send it.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-smart-input/epic-smart-input.md, section Requirements
- related — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-suggested-replies.md

## Notes

- Decision: 2026-12-26 — This story ships recall alone. The epic planned this for the case that Codex gives no suggestions, and a trial showed that case.
- Decision: 2026-12-26 — While a recalled message is unchanged, ↑ and ↓ always change the message, also in one with several lines. ← and → move the cursor.
- Checked in the code: a reopened chat shows the latest 200 entries, so recall goes back that far there.
- For the builder: the box of a running chat is a SwiftUI text field, the one of a new chat an `NSTextView`. The next story needs the second kind for images, so use it here too.
