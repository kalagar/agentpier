---
id: 18
type: story
title: "The agent continues in a new chat"
invariants: ["INV-1", "INV-3", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: medium
---

# The agent continues in a new chat

## Description

Mansour can tell the agent to start something "in a fresh session", "in a new session" or "in a new chat". The agent then opens a new chat tab in the main area, and the work continues there.

- **Today:** the agent cannot open tabs in AgentPier. Mansour opens a new session and explains the task again.
- **Needed:** AgentPier gives the agent an ability to open a new chat, and the permission to use it.
- **When:** this is for the future. It is not part of the current build order.

## Requirements

- **REQ-01 — New tab:** WHEN Mansour asks the agent to start or continue something in a new chat, AgentPier shall open a new chat tab in the main area.
- **REQ-02 — Continues there:** WHEN the agent opens a new chat, AgentPier shall start the requested task in that chat, with a first message from the agent that describes it.
- **REQ-03 — Own words:** The agent shall recognize the request from its meaning, without a fixed command.
- **REQ-04 — Only when asked:** The agent shall not open a new chat that Mansour did not ask for.
- **REQ-05 — Same place:** AgentPier shall start the new chat with the project folder and account of the chat that opened it.
- **REQ-06 — Old chat stays:** WHEN the agent opens a new chat, AgentPier shall keep the first chat open and unchanged.
- **REQ-07 — Failure:** IF the new chat cannot start, THEN AgentPier shall show the reason, and the agent shall learn that it did not start.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-3` (Agent settings are read-only), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: opening a new session by hand, and the permission level of the first chat.
- Out: side chats in the side panel. They are the story "Ask on the side".

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-02 | Discuss a task, then say "start this in a fresh session" | A new chat tab opens in the main area, and the agent there works on that task | By hand in the app |
| REQ-03 | Ask with "new session", "new chat" and other words | A new chat opens each time | By hand in the app |
| REQ-04 | Give a large task without asking for a new chat | No new tab opens | By hand in the app |
| REQ-05, INV-6 | Ask in a chat of the second account | The new tab shows and uses the same account and folder | By hand in the app |
| REQ-06 | Go back to the first chat and send a message | It answers as before | By hand in the app |
| REQ-07 | Ask while the new chat cannot start | The reason shows, and the agent does not claim success | By hand in the app |
| INV-1 | Search the preferences for the text of the first message | No match | By hand |
| INV-3 | Compare the agent settings files before and after | No change | By hand |
| INV-7 | Restart AgentPier and reopen the new chat | Nothing is sent until Mansour presses Return | By hand in the app |

Verify: In a chat, say "start this in a fresh session" and see that a new tab opens and the work continues there.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, by voice, 2026-12-28: when he asks to start something in a fresh session, a new session or a new chat, the agent should open a new tab in the main area and continue there. It needs the permission or ability to do so.
- Decision: 2026-12-28 — Backlog only. Stated by Mansour.
- Assumption: "Continue" means that the agent writes a summary of the task as the first message. The new chat does not get the full old conversation.
- Assumption: The new chat uses the same account and folder.
- Open question: Does the new chat start at once, or does Mansour confirm first? Owner: Mansour.
- Open question: Does the new tab come to the front, or open in the background? Owner: Mansour.
- Open question: Which model and permission level does the new chat get? A new chat must not get more rights without Mansour's choice. Owner: Mansour.
- Open question: Does the first version cover both Claude and Codex? Owner: Mansour.
