---
type: epic
title: "Side panel"
parent: initiative-desktop-app
covers: ["CAP-2", "CAP-8"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/ux-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: []
refined: true
risk: high
---

# Side panel

## Description

The right side panel becomes a container for tabs. Beside each chat, Mansour opens any number of terminals, changes views, browser pages and side chats, and closes them freely. The main area then holds only chats. Today terminals open as main tabs, and the panel holds one terminal per project.

## Outcome

Mansour runs commands, checks edits, looks at pages and asks side questions beside a chat, without leaving AgentPier (OKR-1, Good; OKR-2, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2, S3, S4 |
| OKR-2 | Tabs or conversations lost after an accidental close, over the same days | Every tab is lost | 0 | 0 | 0 | Same tally, plus a forced quit before each release | S1 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements
**The container**

- **E07-REQ-01 — Choose a type:** WHEN Mansour clicks "+" in the side panel, AgentPier shall show a menu of the tab types side chat, terminal, changes, browser and MCP.
- **E07-REQ-02 — Open:** WHEN Mansour chooses a type, AgentPier shall open a new side panel tab of that type.
- **E07-REQ-03 — Any number:** AgentPier shall allow any number of side panel tabs of each type.
- **E07-REQ-04 — Mixed row:** AgentPier shall show side panel tabs of all types in one row.
- **E07-REQ-05 — Scroll:** WHILE the side panel tabs do not fit the width of the side panel, AgentPier shall let Mansour scroll their row.
- **E07-REQ-06 — Close:** WHEN Mansour closes a side panel tab, AgentPier shall remove that tab from the row.
- **E07-REQ-07 — Terminals only here:** AgentPier shall open each new terminal as a side panel tab.

**Tabs belong to a chat**

- **E07-REQ-08 — Own row:** WHEN Mansour selects a main chat, AgentPier shall show only the side panel tabs of that chat.
- **E07-REQ-09 — Keeps running:** WHILE a terminal belongs to a chat that is not selected, AgentPier shall keep that terminal running.
- **E07-REQ-10 — Closed with the chat:** WHEN Mansour closes a main chat, AgentPier shall close the side panel tabs of that chat.
- **E07-REQ-11 — Warn first:** IF closing a tab or chat would end a running terminal command, THEN AgentPier shall ask for confirmation.
- **E07-REQ-12 (OKR-2) — Restore:** WHEN AgentPier opens, AgentPier shall restore the side panel tabs of each restored chat, except side chats.
- **E07-REQ-21 (OKR-2) — Restore count:** WHEN AgentPier opens, AgentPier shall log how many side panel tabs it restored and how many failed.

**Side chat**

- **E07-REQ-13 — Knows the chat:** WHEN Mansour asks a question in a side chat, AgentPier shall answer with the conversation of its main chat as context.
- **E07-REQ-14 — Adds nothing:** AgentPier shall not add side chat messages to the main chat.
- **E07-REQ-15 — No interruption:** WHILE the agent of the main chat is working, AgentPier shall answer side chat questions without stopping that agent.
- **E07-REQ-16 — Changes no files:** AgentPier shall prevent a side chat from changing files.
- **E07-REQ-28 — Runs no commands:** AgentPier shall prevent a side chat from running commands.
- **E07-REQ-22 — Same account:** AgentPier shall run a side chat under the account of its main chat.
- **E07-REQ-23 — Not under Earlier:** AgentPier shall not list side chats as past conversations.
- **E07-REQ-26 — No answer:** IF a side chat cannot answer, THEN AgentPier shall show the reason in the side chat.

**Changes, browser and terminal**

- **E07-REQ-17 — This chat's edits:** A changes tab shall show each file that the agent of its chat edited, with the diff.
- **E07-REQ-18 — Browser:** WHEN Mansour enters an address in a browser tab, AgentPier shall show that page in the tab.
- **E07-REQ-19 — Page fails:** IF a page cannot be loaded, THEN AgentPier shall show the reason in the browser tab.
- **E07-REQ-20 — Terminal folder:** WHEN Mansour opens a terminal, AgentPier shall start their login shell in the folder in which the chat works.
- **E07-REQ-27 — Terminal shortcut:** WHEN Mansour presses ⌘T with a chat selected, AgentPier shall open a terminal in the side panel of that chat.
- **E07-REQ-25 — No chat open:** WHEN Mansour presses ⌘T in a project without an open chat, AgentPier shall open a new chat with a terminal in its side panel.
- **E07-REQ-24 — Old terminal tabs:** WHEN AgentPier finds a saved main terminal tab from an earlier version, AgentPier shall reopen it in the side panel of the last selected chat of that project, or of a new chat if the project has none.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Terminals move into side panel tabs | E07-REQ-01, E07-REQ-02, E07-REQ-03, E07-REQ-04, E07-REQ-05, E07-REQ-06, E07-REQ-07, E07-REQ-08, E07-REQ-09, E07-REQ-10, E07-REQ-11, E07-REQ-12, E07-REQ-21, E07-REQ-20, E07-REQ-27, E07-REQ-25, E07-REQ-24 | INV-1, INV-4, INV-5, INV-6, INV-7 | OKR-1, OKR-2 |
| **S2** | See this chat's edits | E07-REQ-17 | INV-5 | OKR-1 |
| **S3** | Look at a page beside the chat | E07-REQ-18, E07-REQ-19 | INV-5 | OKR-1 |
| **S4** | Ask on the side | E07-REQ-13, E07-REQ-14, E07-REQ-15, E07-REQ-16, E07-REQ-28, E07-REQ-22, E07-REQ-23, E07-REQ-26 | INV-1, INV-2, INV-3, INV-5, INV-6, INV-7 | OKR-1 |

## Done when

- Two chats of one project each keep their own side panel tabs, and a command in the chat that is not selected runs on.
- The main area offers only chats: no terminal in its tabs, its "+" menu or its empty page.
- After a forced quit, every side panel tab except side chats is back with its chat (OKR-2, INV-4).
- An agent's edits, a local web page and a side question can each be read beside the chat (OKR-1).
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: the agent sees or controls the browser; owner: epic-agent-browser.
- Non-goal: the content of the MCP list; owner: backlog story "Control MCP servers from a chat".
- Non-goal: changing or reverting files from a changes tab.
- Non-goal: showing files in a changes tab that a command, Mansour or another chat changed.
- Touch point: the folder in which a chat works; owner: backlog story "See the branch and turn worktrees on or off".

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md, section Rules, edge cases and failure modes
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/ux-epic-side-panel.md, section Screens and IA (all Figma frames)
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, section Surfaces
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316 (04e Terminals, with 04f to 04m beside it)

## Notes

- Decision: 2026-12-27 — The split and its order come from the epic PRD. Each story adds a tab type to the code that S1 builds, so they run one after another.
- Decision: 2026-12-27 — This epic is built before Copilot accounts. Stated by Mansour.
- Decision: 2026-12-27 — The "+" menu lists a type once its story is built. So E07-REQ-01 is complete only after S4 and the MCP story, which does not block closing this epic.
- Decision: 2026-12-27 — It replaces the terminal tabs and the one side panel terminal per project of E01 once S1 is built.
- Decision: 2026-12-27 — The UX design is final, for all four stories. The new Figma frames replace the panel and the terminal tabs drawn in frames 01 to 04d. Approved by Mansour.
- Decision: 2026-12-27 — A chat can have several side chats. They are gone after a restart, so no questions are stored (INV-1), and E07-REQ-12 now excludes them. Approved by Mansour.
- Decision: 2026-12-28 — S4 replaces the story "Ask a side question with /btw" (id 12, only on the branch `fix/settings-sign-in-out`), which is not built. A side chat opens only from the side panel; typing `/btw` is not part of S4. Approved by Mansour.
- Decision: 2026-12-28 — A side chat runs no commands, in Claude and in Codex (E07-REQ-28). Approved by Mansour.
- Decision: 2026-12-28 — Claude and Codex can answer about a running conversation without adding to it. Settled by a trial; the details are in the Notes of S4.
- Parked: OKR-1 has no measure of its own here. The days log of E01 (E01-REQ-21) measures it.
- Assumption: A side chat uses the account of its main chat (E07-REQ-22).
- Assumption: Terminal tabs saved by an earlier version move into the side panel (E07-REQ-24).
- Assumption: A changes tab is view only.
- Assumption: ⌘T with a chat selected opens a terminal in its side panel (E07-REQ-27).
