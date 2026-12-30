---
id: 19
type: story
title: "Commands show in the side panel, not in the chat"
invariants: ["INV-1", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: []
refined: false
hitl: false
risk: medium
---

# Commands show in the side panel, not in the chat

## Description

The chat no longer shows the terminal commands that an agent runs. Mansour finds them in the right side panel, as background processes.

- **Today:** each command takes its own card in the chat, such as "Run uv run … Done". Several in a row push the conversation apart.
- **Needed:** the chat holds the conversation, and the side panel lists the commands of that chat with their state and output.
- **When:** this is for the future. It is not part of the current build order.

## Requirements

- **REQ-01 — Not in the chat:** AgentPier shall not show command cards in the main chat.
- **REQ-02 — Listed in the side panel:** WHEN an agent runs a command, AgentPier shall list that command in the side panel of its chat.
- **REQ-03 — State:** The side panel shall show one state for each command: running, done, failed or stopped.
- **REQ-04 — Output:** WHEN Mansour clicks a command in the side panel, AgentPier shall show its full text and output.
- **REQ-05 — Own chat only:** The side panel shall list only the commands of the selected chat.
- **REQ-06 — Restored chats:** WHEN AgentPier restores a chat, AgentPier shall list its earlier commands in the side panel.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working)
- Must not change: requests for permission to run a command. They stay in the chat, where Mansour answers them.
- Must not change: edit cards, and the terminals that Mansour opens in the side panel.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-02 | Ask Claude, then Codex, to run three commands | No command card in the chat; three commands in the side panel | By hand in the app |
| REQ-03 | Run a long command, a failing one, and one that is stopped | Running, then done; failed; stopped | By hand in the app |
| REQ-04 | Click a finished command | Its full text and output show | By hand in the app |
| REQ-05 | Run commands in two chats and switch between them | Each chat lists only its own commands | By hand in the app |
| REQ-06 | Restart AgentPier and open the chat | The earlier commands are listed; none is in the chat | By hand in the app |
| Permission | Ask for a command that needs approval | The request shows in the chat and can be answered | By hand in the app |
| INV-1 | Search the preferences for the text of a prompt | No match | By hand |
| INV-5 | `./install.sh --yes --home "$(mktemp -d)"` | The installer finishes without an error | Shell |

Verify: Ask an agent to run its tests. The chat shows no command card, and the side panel shows the command with its state and output.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md, section Requirements (E05-REQ-16, E05-REQ-17, E05-REQ-20)
- related — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, section Surfaces

## Notes

- Source: Mansour, 2026-12-28, with a screenshot of three "Run … Done" cards: he does not want to see terminal output in the chat, but wants to see it as a background process in the right side panel.
- Decision: 2026-12-28 — Backlog only. Stated by Mansour.
- Once built, this replaces the command cards in the chat from "See what changed and what ran" (E05-REQ-16, E05-REQ-17, and E05-REQ-20 for commands). That story is done and stays as it is.
- Assumption: This covers Claude and Codex chats.
- Assumption: Permission requests stay in the chat, because the agent waits for them.
- Decision: 2026-12-30 — A failed command does not show in the chat. Confirmed by Mansour, as built in `053a5e5`.
- Decision: 2026-12-30 — While the agent works, a button over the end of the chat shows the number of tasks and how many are running. It opens the list. Confirmed by Mansour, as built in `053a5e5`.
- Decision: 2026-12-30 — The list is its own side panel tab type, Background Tasks. It does not open by itself. Confirmed by Mansour, as built in `053a5e5`.
- Decision: 2026-12-30 — File reads, searches and other tool calls move to the list too. Edit cards stay in the chat. Confirmed by Mansour, as built in `053a5e5`.
