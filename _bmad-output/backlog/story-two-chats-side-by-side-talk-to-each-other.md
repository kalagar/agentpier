---
id: 25
type: story
title: "Two chats side by side talk to each other"
invariants: ["INV-1", "INV-3", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: high
---

# Two chats side by side talk to each other

## Description

Mansour can see two chats side by side, each with its own model. The two agents know about each other, read each other's chat and send each other messages.

- **Today:** AgentPier shows one chat at a time in the main area. Agents of two chats cannot reach each other.
- **Needed:** a side by side view of two chats, and a way for each agent to find, read and message the other.

## Requirements

- **REQ-01 — Side by side:** WHEN Mansour opens a second chat beside the first, AgentPier shall show both chats as two panes of the same window.
- **REQ-02 — Own model:** AgentPier shall let Mansour choose the model of each of the two chats separately.
- **REQ-03 — Find the other:** WHILE two chats are side by side, AgentPier shall give each agent the chat ID of the other.
- **REQ-04 — Read:** WHEN an agent asks to read the other chat, AgentPier shall give it that chat's messages.
- **REQ-05 — Send:** WHEN an agent sends a message or comment to the other chat, AgentPier shall show it in the other chat and wait for Mansour before that agent acts on it.
- **REQ-06 — Both ways:** AgentPier shall offer reading and sending to the left agent and to the right agent alike.
- **REQ-07 — Visible sender:** AgentPier shall show each message from the other agent as coming from that agent, not from Mansour.
- **REQ-08 — Failure:** IF a message cannot be delivered, THEN AgentPier shall tell the sending agent the reason.

- **REQ-09 — All agents:** AgentPier shall offer reading and sending between Claude, Codex and Copilot chats in any pairing.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-3` (Agent settings are read-only), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: a single chat in the main area, and the permission level of each chat.
- Out: more than two chats side by side.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-02 | Open two chats side by side with two models | Both show, each with its own model | By hand in the app |
| REQ-03, REQ-04 | Tell the left agent to read what the right one said | It reports the right chat's content | By hand in the app |
| REQ-05, REQ-07 | Tell the left agent to send a comment to the right one | It shows in the right chat, marked as from the left agent, and waits for Mansour | By hand in the app |
| REQ-06 | Repeat both cases from the right chat | Same results | By hand in the app |
| REQ-08 | Send to a chat that was closed | The sending agent gets the reason | By hand in the app |
| REQ-09 | Pair Claude, Codex and Copilot, each with each, and send both ways | Every pairing reads and sends | By hand in the app |
| INV-1 | Search the preferences for the message text | No match | By hand |
| INV-3 | Compare the agent settings files before and after | No change | By hand |
| INV-6 | Use two accounts, one per side | Each chat keeps its account and folder | By hand in the app |
| INV-7 | Restart AgentPier with both chats | Nothing is sent until Mansour presses Return | By hand in the app |

Verify: Put two chats side by side and have one agent ask the other a question and use the answer.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, by voice, 2026-12-31: two panes or windows side by side, each with its own model, whose agents see each other, read each other and comment to each other.
- Risk: high, because two agents that message each other can run up cost or act on each other's words unwatched. Extra check: let them talk and confirm that Mansour can stop it.
- Assumption: A message from the other agent gives no new permission. Each chat still asks as before.
- Decision: 2026-12-31 — Two panes in one window, not two windows. Stated by Mansour.
- Decision: 2026-12-31 — A message from the other agent waits for Mansour. It does not start that agent by itself. Stated by Mansour, so no limit on the number of messages is needed.
- Decision: 2026-12-31 — The first version works with Claude, Codex and Copilot, in any pairing. Stated by Mansour.
- Open question: The two chats need a design. Figma decides UI, and missing screens go to Stitch first. Owner: Mansour, with Sally.
