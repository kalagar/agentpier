---
id: 26
type: story
title: "Pasting a link onto selected words makes a hyperlink"
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: medium
---

# Pasting a link onto selected words makes a hyperlink

## Description

In a message box, selecting words and pasting a web address turns those words into a link.

- **In the box:** the words show underlined and the address is hidden. Today the address replaces the words.
- **To the agent:** the link is sent as `[words](address)`.
- **In the chat:** your message shows the words as a clickable link.
- **Risk:** medium, because the address is hidden, so a lost or wrong one would reach the agent unseen.

## Requirements

- **REQ-01 — Make a link:** WHEN Mansour pastes one web address while words on one line are selected in a message box, AgentPier shall show those words as an underlined link to that address.
- **REQ-02 — Other pastes:** IF the clipboard is not one `http` or `https` address, or no words are selected, or the selection runs over several lines, THEN AgentPier shall paste as it does today.
- **REQ-03 — Send:** WHEN Mansour sends a message with a link, AgentPier shall send the link as `[words](address)`.
- **REQ-04 — Exact address:** AgentPier shall send the pasted address unchanged in where it leads.
- **REQ-05 — Undo:** WHEN Mansour presses Command-Z right after making a link, AgentPier shall show the selected words without the link.
- **REQ-06 — Edit the words:** WHEN Mansour edits text inside a link, AgentPier shall keep the link on the edited words.
- **REQ-07 — Type after:** WHEN Mansour types right after a link, AgentPier shall add plain text.
- **REQ-08 — Draft:** WHEN Mansour returns to a message box with an unsent link, AgentPier shall still show the link.
- **REQ-09 — Earlier message:** WHEN Mansour brings back an earlier message with the arrow keys, AgentPier shall show its links as links.
- **REQ-10 — Sent message:** AgentPier shall show each `[words](address)` web link in Mansour's messages, pasted or typed, as clickable words with the address hidden, except in code or as an image.
- **REQ-11 — Open:** WHEN Mansour clicks a link in a sent message, AgentPier shall open the address in the same way as a link in an agent's answer.
- **REQ-12 — Replace a link:** WHEN Mansour pastes one web address while the selected words are a link, AgentPier shall give that link the new address.
- **REQ-13 — Brackets in words:** IF the linked words contain `[` or `]`, THEN AgentPier shall send and show a working link with the words as selected.
- **REQ-14 — Show the address:** WHILE the pointer is over a link in a message box or a sent message, AgentPier shall show its address.
- **REQ-15 — Copy:** WHEN Mansour copies a link out of a message box, AgentPier shall put `[words](address)` on the clipboard.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working)
- Must not change: pasting files and images attaches them.
- Must not change: other Markdown in Mansour's messages shows as typed.
- Must not change: terminal tabs keep the paste of the program that runs in them.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-03 | Select two words in a Claude chat, paste an address, send | The words are underlined, and the agent gets `[words](address)` | Self-check and by hand |
| REQ-02 | Paste an address with nothing selected, then plain text onto selected words | Both paste as today | Self-check |
| REQ-04 | Use an address with brackets, `?` and `#` | The sent link leads to the same page | Self-check |
| REQ-05, REQ-06, REQ-07 | Undo, edit inside the link, type after it | As each requirement says | Self-check and by hand |
| REQ-08, REQ-09 | Switch tabs and back, close and reopen the tab, quit and reopen the app, then recall the sent message | The link is still there | By hand in the app |
| REQ-10, REQ-11 | Send a link, click it, then reopen the chat from history | Clickable words that open the page | By hand in the app |
| REQ-01 | Repeat in a Codex chat, a side chat and New chat | Same result | By hand in the app |
| REQ-02, REQ-12 | Paste an address onto a link, then onto a selection of two lines | The link gets the new address; the two lines are replaced as today | Self-check |
| REQ-13 | Link words that contain `[` and `]`, then send | The words show as selected and open the address | Self-check |
| REQ-14 | Hold the pointer over a link in the box and in a sent message | The address shows | By hand in the app |
| REQ-15 | Copy a link from the box and paste it into another app | `[words](address)` | Self-check |
| REQ-10 | Send a typed web link, one in backticks and one written as an image | Only the first is clickable | Self-check |
| Unchanged | Paste an image, and text with `**stars**` | Attached, and shown as typed | By hand in the app |

Verify: In a running chat, select a word, paste a web address, send, and click the word in your sent message.

## Notes

- Source: Mansour, 2027-01-01: "when I select a text in the chat input and then paste a link to it, the text should be come a hyperlink".
- Decision: 2027-01-01 — The box shows a real link, not Markdown text.
- Decision: 2027-01-01 — A sent message shows the link as clickable words.
- Decision: 2027-01-01 — "Message box" means running chats, side chats and the New chat screen.
- Decision: 2027-01-01 — Holding the pointer over a link, in the box or in a sent message, shows its address.
- Decision: 2027-01-01 — A `[words](address)` web link typed by hand also shows as a link once sent.
- Decision: 2027-01-01 — Copying a link out of the box gives `[words](address)`.
- Decision: 2027-01-01 — Pasting an address onto a link replaces its address. A selection over several lines pastes as today.
- Decision: 2027-01-01 — Tab titles, past conversations and search may show the full `[words](address)`.
- Also: the side chat box is a plain text field today (`composer/Sources/AgentPier/Workspace/SideChatView.swift`). It cannot show a link, so it has to be rebuilt on the message editor or similar.
