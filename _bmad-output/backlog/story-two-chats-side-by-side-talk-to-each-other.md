---
id: 25
type: story
title: "One chat sends a prompt to the chat beside it and gets the reply"
invariants: ["INV-1", "INV-3", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: high
---

# One chat sends a prompt to the chat beside it and gets the reply

## Description

Mansour can see two chats side by side, each with its own account and model. He can ask one agent to write a prompt, send it to the other chat and get the reply back.

- **Today:** AgentPier shows one chat at a time in the main area. Mansour carries prompts and replies between chats by hand.
- **Needed:** a side by side view of two chats, and a way for one agent to send a prompt to the other and receive the reply.

## Requirements

- **REQ-01 — Side by side:** WHEN Mansour opens a second chat beside the first, AgentPier shall show both chats as two panes of the same window.
- **REQ-02 — Own model:** AgentPier shall let Mansour choose the model of each of the two chats separately.
- **REQ-03 — Find the other:** WHILE two chats are side by side, AgentPier shall give each agent the chat ID of the other.
- **REQ-04 — Send a prompt:** WHEN Mansour asks an agent to send a prompt to the other chat, AgentPier shall show that prompt in the other chat.
- **REQ-05 — Waits:** WHEN a prompt from the other agent arrives, AgentPier shall wait for Mansour before the receiving agent acts on it.
- **REQ-10 — Reply returns:** WHEN the receiving agent finishes its reply, AgentPier shall return that reply to the chat that asked, where the agent continues by itself.
- **REQ-06 — Both ways:** AgentPier shall offer sending and replying to the left agent and to the right agent alike.
- **REQ-07 — Visible sender:** AgentPier shall show each prompt or reply from the other agent as coming from that agent, not from Mansour.
- **REQ-08 — Failure:** IF a prompt or reply cannot be delivered, THEN AgentPier shall tell the asking agent the reason.

- **REQ-09 — All agents:** AgentPier shall offer sending and replying between Claude, Codex and Copilot chats in any pairing.
- **REQ-11 — One grouped tab:** WHILE two chats are side by side, AgentPier shall show their tabs as one tab with two halves, shaded from the left account's colour to the right's. Each half keeps its icon, title, state and close button; the group has no close button of its own.
- **REQ-12 — Split button:** AgentPier shall offer on each chat a button that opens beside it a new chat (any account), an open chat, or the side panel's terminal or browser.
- **REQ-13 — Switch away:** WHEN Mansour selects another tab, AgentPier shall keep the pair, and selecting either half shows both again.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-3` (Agent settings are read-only), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: a single chat in the main area, and the permission level of each chat.
- Out: more than two chats side by side.
- Out: an agent reading the other chat.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-02 | Open two chats side by side with two models | Both show, each with its own model | By hand in the app |
| REQ-03, REQ-04, REQ-05 | Tell the left agent to send a prompt to the right one | The prompt shows in the right chat, marked as from the left agent, and waits for Mansour | By hand in the app |
| REQ-10, REQ-07 | Start that prompt and let the right agent finish | The reply reaches the left chat, marked as from the right agent, and the left agent continues by itself | By hand in the app |
| REQ-06 | Repeat both cases from the right chat | Same results | By hand in the app |
| REQ-08 | Send to a chat that was closed | The sending agent gets the reason | By hand in the app |
| REQ-09 | Pair Claude, Codex and Copilot, each with each, and send both ways | Every pairing sends and gets the reply | By hand in the app |
| INV-1 | Search the preferences for the prompt and reply text | No match | By hand |
| INV-3 | Compare the agent settings files before and after | No change | By hand |
| INV-6 | Use two accounts, one per side | Each chat keeps its account and folder | By hand in the app |
| INV-7 | Restart AgentPier with both chats | Nothing is sent until Mansour presses Return | By hand in the app |

Verify: Put two chats side by side, have one agent send the other a prompt and use the reply.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, by voice, 2026-12-31: two panes or windows side by side, each with its own model, whose agents see each other, read each other and comment to each other.
- Risk: high, because two agents that message each other can run up cost or act on each other's words unwatched. Extra check: let them talk and confirm that Mansour can stop it.
- Assumption: A message from the other agent gives no new permission. Each chat still asks as before.
- Decision: 2026-12-31 — Two panes in one window, not two windows. Stated by Mansour.
- Decision: 2026-12-31 — A prompt from the other agent waits for Mansour. It does not start that agent by itself. Stated by Mansour, so no limit on the number of messages is needed.
- Decision: 2026-12-31 — The first version works with Claude, Codex and Copilot, in any pairing. Stated by Mansour.
- Design: Figma frames 14 (105:4754), 14b (105:5256) and 14c (106:5171). Approved by Mansour, 2026-12-31.
- Decision: 2026-12-31 — One agent sends a prompt and gets the reply. The agents do not read each other's chats. Stated by Mansour, by voice.
- Decision: 2026-12-31 — The reply makes the asking agent continue by itself. Stated by Mansour.
- Unknown: whether Claude, Codex and Copilot can each take a tool from AgentPier at launch, without writing agent settings. Check this first.
