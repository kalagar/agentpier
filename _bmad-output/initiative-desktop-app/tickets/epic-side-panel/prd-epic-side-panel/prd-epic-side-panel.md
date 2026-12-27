---
title: "Side panel"
template: prd-epic
version: 1.2.0
status: final
created: "2026-12-27"
updated: "2026-12-27"
sources:
  - ../../../prd-desktop-app/prd-desktop-app.md
  - ../../../initiative-desktop-app.md
  - ../../../research-desktop-ux.md
  - ../../epic-projects-and-tabs/epic-projects-and-tabs.md
  - ../../epic-readable-transcript/epic-readable-transcript.md
  - ../../../../backlog/story-control-mcp-servers-from-a-chat.md
  - ../../../../backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md
  - ../../../../../composer/Sources/AgentPier/Workspace
---

# Side panel

## Table of Contents
- [Context](#context): goal, decisions and what is out
- [Journeys and flows](#journeys-and-flows): the panel in use
- [Requirements](#requirements): what AgentPier must do
- [Rules, edge cases and failure modes](#rules-edge-cases-and-failure-modes): what happens when
- [Instrumentation](#instrumentation): how success is read
- [Seams](#seams): other epics and tools
- [Changes to the parent](#changes-to-the-parent): earlier decisions this replaces
- [Chunky story slice map](#chunky-story-slice-map): stories and coverage
- [Open questions](#open-questions): what is still undecided
- [Assumptions](#assumptions): what Mansour has not confirmed

## Context
Parent: [AgentPier desktop app](../../../prd-desktop-app/prd-desktop-app.md). Epic: [E07, Side panel](../../../prd-desktop-app/prd-desktop-app.md#e07-side-panel).

**Objective:** The main area holds only chats. Everything Mansour uses beside a chat opens as a tab in the right side panel.

**Stated by Mansour, 2026-12-27:**

- The side panel is a container for tabs of different types. It is not a terminal, a chat or an MCP list itself.
- It holds any number of tabs, also several of the same type, such as five terminals or several side chats.
- When the tabs no longer fit, their row scrolls.
- A new terminal opens only in the side panel, never in the main area.
- The tab types for now are side chat, terminal, changes and built-in browser. MCP is one more type.
- Mansour can open and close a tab of any type. Opening a tab shows a dropdown that asks for the type.
- A side chat answers questions about the current chat. It knows that chat, adds nothing to it and does not interrupt its agent.
- Each main chat has its own side panel tabs. Selecting another chat swaps the whole row.
- A changes tab shows only the edits of its chat's agent.
- The browser is for Mansour and for the agent. The agent's part is planned as a separate epic, because it needs its own permission rules.

- **Moves:** daily driver (OKR-1) → Good, nothing lost (OKR-2) → Good.
- **Bound by:** no stored prompts (INV-1), hands off logins (INV-2), agent settings are read-only (INV-3), close is safe (INV-4), launcher keeps working (INV-5), right account, right folder (INV-6), resume waits for you (INV-7).
- **Out:** the agent seeing or controlling the browser (separate epic); the content of the MCP list (backlog story "Control MCP servers from a chat"); reverting or editing files from a changes tab.

**In the app today:** terminals open as main tabs (⌘T), and the side panel (⌘J) holds one more terminal per project, without tabs.

## Journeys and flows
### E07-UJ-1: Work beside a chat
1. Mansour is in the chat "Fix login" and opens the side panel. They click "+", and a menu asks for the type (E07-REQ-01).
2. They choose Terminal and start the dev server. They open a second terminal for commands (E07-REQ-02, E07-REQ-03, E07-REQ-07).
3. They open a browser tab on `localhost:3000` and see the login page beside the chat (E07-REQ-18).
4. With seven tabs open, they scroll the row to reach the first one (E07-REQ-05).

### E07-UJ-2: Two chats, two sets of tabs
1. They select the chat "Write docs". Its own side panel tabs replace the row (E07-REQ-08).
2. They return to "Fix login". The dev server is still running (E07-REQ-09).

### E07-UJ-3: Ask on the side
1. The agent of "Fix login" is working. Mansour opens a side chat and asks "Why did you choose cookies?" (E07-REQ-13).
2. The answer appears in the side chat. The agent keeps working, and the main chat shows nothing new (E07-REQ-14, E07-REQ-15).

### E07-UJ-4: Check the edits
1. The agent finishes. Mansour opens a changes tab and reads the diff of each file that the agent edited (E07-REQ-17).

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

## Rules, edge cases and failure modes
| Case | What happens |
|---|---|
| ⌘T | Opens a terminal in the side panel of the selected chat, and shows the panel if it is hidden |
| ⌘W | Closes the side panel tab if the keyboard is in the side panel, otherwise the main chat |
| ⌘J | Shows or hides the side panel; hidden terminals keep running |
| Panel without tabs | Offers the five types |
| Project without an open chat | There are no side panel tabs; ⌘T opens a new chat with a terminal beside it (E07-REQ-25) |
| `/mcp` | Selects the chat's MCP tab, or opens one |
| Side chat in a chat without messages | Not available, because there is nothing to ask about |
| Files changed by a command, by hand or by another chat | Not in the changes tab; it shows only the agent's own edits |
| Chat has made no edits | The changes tab says so |
| Terminal after a restart | A fresh shell; old output and running commands are gone |
| Side chat after a restart | Gone, so that no questions are stored |
| Project folder missing | No terminal starts, as today |

## Instrumentation
| Measure | Read from | Read by |
|---|---|---|
| Nothing lost (OKR-2) | The restore log, now with side panel tabs (E07-REQ-21) | Mansour, weekly |
| Daily driver (OKR-1) | The existing days log (E01-REQ-21); this epic adds nothing | Mansour, weekly |

## Seams
| Other side | What this epic needs or offers | When it is unavailable |
|---|---|---|
| Claude Code CLI and Codex app-server | A way to ask about a conversation without adding to it. Not tried (E07-OQ-2) | The side chat shows the reason |
| E05 Readable transcript | The edits and diffs that the edit cards already show | The changes tab says that it cannot read the edits |
| Backlog: Control MCP servers from a chat | Offers the tab in which the MCP list appears | That story has no place for its list |
| Backlog: Worktrees | The folder in which a chat works | Terminals start in the project folder |
| Separate epic: the agent uses the browser | Offers the browser tab | Only Mansour uses the browser |

## Changes to the parent
Applied to the [initiative PRD](../../../prd-desktop-app/prd-desktop-app.md) on 2026-12-27, with Mansour's agreement: main tabs are chats only, side panel tabs are a noun of their own, new side panels are no longer "later", and the epic map has E07 and E08.

Still to change in the tickets, by Sofia:

| Ticket | Says today | Change |
|---|---|---|
| Initiative, non-goal | No new side panels until there is a concrete need | Remove the non-goal; add E07, E08, CAP-8 and CAP-9 |
| E01, open a tab (E01-REQ-02), terminal tab (E01-REQ-06), and the decision on the side panel terminal | A main tab can be a terminal | Main tabs are chats only |
| E01, side panel terminal (E01-REQ-27) | One per project, separate from terminal tabs | Any number per chat, all in the side panel |
| E03, search with ⌘K | "New terminal" opens a main tab | It opens a terminal in the side panel |
| E05, non-goal and decision | No Changes panel | E07 owns the changes tab |
| Backlog, MCP servers, with its UX files and Figma 04b | MCP is a fixed third tab | MCP is one tab type, opened and closed like the rest |

## Chunky story slice map
| Story | Outcome | Journeys |
|---|---|---|
| S1 Terminals move into side panel tabs | The tab row works with terminals, per chat, and comes back after a restart. The main area holds only chats | E07-UJ-1, E07-UJ-2 |
| S2 See this chat's edits | A changes tab lists the agent's edits | E07-UJ-4 |
| S3 Look at a page beside the chat | A browser tab shows a page | E07-UJ-1 |
| S4 Ask on the side | A side chat answers without touching the main chat | E07-UJ-3 |

The "+" menu lists a type once its story is built. The MCP type comes with the existing backlog story, after S1.

**Coverage**

| Item | Story |
|---|---|
| E07-REQ-01 to E07-REQ-12, E07-REQ-20, E07-REQ-21, E07-REQ-24, E07-REQ-25, E07-REQ-27 | S1 |
| E07-REQ-17 | S2 |
| E07-REQ-18, E07-REQ-19 | S3 |
| E07-REQ-13 to E07-REQ-16, E07-REQ-22, E07-REQ-23, E07-REQ-26 | S4 |
| INV-1 | S1, S4 |
| INV-2, INV-3 | S4 |
| INV-4 | S1 |
| INV-5 | S1 to S4 |
| INV-6 | S1, S4 |
| INV-7 | S1, S4 |

## Open questions
| ID | Question | Owner | Needed |
|---|---|---|---|
| E07-OQ-2 | **Side chat connection:** can Claude and Codex answer about a running conversation without adding to it? | Builder of S4, in a first trial | Before S4; blocks E07-REQ-13 to E07-REQ-15 |

**For E08, the agent uses the browser:** the agent can also see and click the page (Mansour, 2026-12-27).

## Assumptions
Changed on 2026-12-27 with the [UX design](../ux-epic-side-panel/ux-epic-side-panel.md), approved by Mansour: E07-REQ-12 excludes side chats.

Drafted by John and not confirmed one by one by Mansour:

- **Side chat account (E07-REQ-22):** the same as the main chat.
- **Old main terminal tabs (E07-REQ-24):** they move into the side panel.
- **Changes tab:** view only.
- **Shortcut:** ⌘T with a chat selected (E07-REQ-27).
- **Rules table:** the panel without tabs, `/mcp`, and a side chat in a chat without messages.
- **Target band:** OKR-1 → Good.
