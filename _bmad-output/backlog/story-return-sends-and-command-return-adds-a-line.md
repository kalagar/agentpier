---
id: 22
type: story
title: "Return sends and Command-Return adds a line in every chat"
invariants: ["INV-5", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: medium
---

# Return sends and Command-Return adds a line in every chat

## Description

In every message box, Return sends and Command-Return starts a new line.

- **New chat screen:** today it is the reverse. Return adds a line and Command-Return starts the chat.
- **Running chat:** Return already sends. Command-Return does nothing.
- **Side chat:** Return already sends. Command-Return needs to add a line.
- **Risk:** medium, because a habit of pressing Return for a new line would send an unfinished message.

## Requirements

- **REQ-01 — Start a chat:** WHEN Mansour presses Return in the message box of the New chat screen, AgentPier shall start the chat.
- **REQ-02 — Send:** WHEN Mansour presses Return in the message box of a running chat or a side chat, AgentPier shall send the message.
- **REQ-03 — New line:** WHEN Mansour presses Command-Return in any of these message boxes, AgentPier shall insert a new line at the cursor.
- **REQ-04 — Nothing sent:** WHEN Mansour presses Command-Return in any of these message boxes, AgentPier shall send nothing.
- **REQ-05 — Unfinished accent:** IF an accent or dictation is unfinished, THEN AgentPier shall not send on Return.
- **REQ-06 — Hints:** AgentPier shall name Return as the send key in every hint, tooltip and accessibility text of these message boxes.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-7` (Resume waits for you)
- Must not change: Return picks the highlighted row of an open suggestion list.
- Must not change: Return on an empty box allows an open approval card.
- Must not change: Option-Return adds a line, and Shift-Return in a running chat sends.
- Must not change: Command-Return in ⌘K search and on the setup screen.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Type a task on New chat and press Return | The chat starts with that task | Self-check and by hand |
| REQ-02 | Type in a running Claude chat, a Codex chat and a side chat, then press Return | Each message is sent once | Self-check and by hand |
| REQ-03, REQ-04 | Press Command-Return in the middle of a text, in each box | The text breaks at the cursor, and nothing is sent | Self-check and by hand |
| REQ-05 | Type an unfinished accent and press Return | The accent is completed, and nothing is sent | By hand in the app |
| REQ-06 | Read the send button and its tooltip on New chat, in both themes | They name Return, not Command-Return | By hand in the app |
| Unchanged | Open the file list, then press Return | The row is inserted, and nothing is sent | By hand in the app |
| INV-5 | Open the launcher, type a task and press Return | The session starts | By hand in the app |

Verify: In New chat, a running chat and a side chat, type two lines using Command-Return, then press Return and see one two-line message sent.

## References

- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (Claude New Session, footer "⌘↩ Start")
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=88-5157 (New Chat v2, button "send ⌘↩")

## Notes

- Source: Mansour, 2026-12-29: "when I hit Enter button in any chat, it should send my message and if I hit cmd+enter it should go to new line in any chat."
- Source conflict: Figma shows Command-Return as the key that starts a chat. The request above says Return. Figma needs the same change.
- Decision: 2026-12-29 — Return starts a chat, against Figma. Approved by Mansour; Figma still to be updated.
- Decision: 2026-12-29 — The launcher's prompt field counts as a chat, so it changes too.
- Decision: 2026-12-29 — Terminal tabs keep the keys of the program that runs in them.
- Decision: 2026-12-29 — Answer fields on question cards do not change.
- Also: README.md tells the reader to press Command-Return to start.
