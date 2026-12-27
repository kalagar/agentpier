---
type: epic
title: "Projects and tabs"
parent: initiative-desktop-app
covers: ["CAP-1", "CAP-2", "CAP-4", "CAP-5"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md", "_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
after: []
refined: true
risk: high
---

# Projects and tabs

## Description

Several projects with several tabs each stay open, come back after any close, and Claude chats suggest a reply. It replaces the flat list of sessions in today's app.

## Outcome

Mansour works in several projects with several tabs each, and closing the app loses nothing (OKR-2, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S4, S5, S6, S7 |
| OKR-2 | Tabs or conversations lost after an accidental close, over the same days | Every tab is lost | 0 | 0 | 0 | Same tally, plus a forced quit before each release | S2, S3 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements

- **E01-REQ-01 — Project list:** The sidebar shall list each project that Mansour added.
- **E01-REQ-02 — Open a tab:** WHEN Mansour opens a tab, AgentPier shall offer an agent session or a terminal.
- **E01-REQ-03 — Choices per tab:** AgentPier shall run each session with the account, model and effort chosen in its tab.
- **E01-REQ-04 — Own tabs:** WHEN Mansour selects a project, AgentPier shall show only the tabs of that project.
- **E01-REQ-05 — Tab status:** Each session tab shall show one state: working, needs an answer, finished unread, idle or stopped.
- **E01-REQ-06 — Terminal tab:** WHEN Mansour opens a terminal tab, AgentPier shall start their login shell in the project folder.
- **E01-REQ-07 — Restore:** WHEN AgentPier opens, AgentPier shall restore the projects, tabs, tab order and selection from the last run.
- **E01-REQ-08 — Unsent text:** WHEN AgentPier opens, AgentPier shall restore the saved unsent text of each tab.
- **E01-REQ-09 — Conversation back:** WHEN Mansour selects a restored session tab, AgentPier shall show its earlier messages.
- **E01-REQ-10 — Stopped notice:** IF the app closed while an agent was working, THEN AgentPier shall mark that tab as stopped.
- **E01-REQ-11 — Continue:** WHEN Mansour sends a message in a restored tab, AgentPier shall continue the same conversation.
- **E01-REQ-12 — Resume fails:** IF a conversation cannot be resumed, THEN AgentPier shall show the reason in its tab.
- **E01-REQ-13 — Damaged state:** IF the saved state cannot be read, THEN AgentPier shall keep the damaged file under another name.
- **E01-REQ-14 — Show:** WHEN Claude sends a suggestion and the input is empty, AgentPier shall show the suggestion as grey text in the input.
- **E01-REQ-15 — Accept:** WHEN Mansour presses Tab on a shown suggestion, AgentPier shall place the text in the input without sending it.
- **E01-REQ-16 — Dismiss:** WHEN Mansour types another character, AgentPier shall remove the suggestion.
- **E01-REQ-17 — Missing folder:** IF a project folder does not exist, THEN AgentPier shall refuse to start an agent or shell in its tabs.
- **E01-REQ-18 — Missing account:** IF the account of a tab is not configured, THEN AgentPier shall refuse to run that tab under another account.
- **E01-REQ-19 — Reopen a tab:** WHEN Mansour presses ⇧⌘T, AgentPier shall reopen the last closed tab.
- **E01-REQ-20 (OKR-2) — Restore count:** WHEN AgentPier opens, AgentPier shall log how many saved tabs it restored and how many failed.
- **E01-REQ-21 (OKR-1) — Days used:** WHEN Mansour sends the first message of a day, AgentPier shall log the date.
- **E01-REQ-22 — Save as you type:** WHEN Mansour stops typing for one second, AgentPier shall save the unsent text of that tab.
- **E01-REQ-23 — Remove a project:** WHEN Mansour confirms the removal of a project, AgentPier shall close its tabs.
- **E01-REQ-24 — Files stay:** WHEN AgentPier removes a project, AgentPier shall leave its folder and conversations on disk.
- **E01-REQ-25 — Starting choices:** WHEN Mansour opens a session tab, AgentPier shall preselect the last account, model and effort used in that project.
- **E01-REQ-26 — Close shortcut:** WHEN Mansour presses ⌘W, AgentPier shall close the selected tab.
- **E01-REQ-27 — Side panel terminal:** AgentPier shall keep one side panel terminal per project, separate from terminal tabs.
- **E01-REQ-28 — Warn while working:** IF Mansour closes a tab or the app while an agent is working, THEN AgentPier shall ask for confirmation.
- **E01-REQ-29 — Stop on quit:** WHEN AgentPier quits, AgentPier shall stop every running agent.
- **E01-REQ-30 — Leftover agent:** IF an agent from the last run is still running, THEN AgentPier shall end it before resuming its conversation.
- **E01-REQ-31 — Sign-in window:** WHEN Mansour signs in to an account, AgentPier shall open the sign-in in its own window.
- **E01-REQ-32 — Fixed project:** AgentPier shall run each tab only in the project that owns the tab.
- **E01-REQ-33 — New Session:** WHEN a new chat opens, AgentPier shall show the shared sidebar, tab strip and centered composer from the approved frames.
- **E01-REQ-34 — Working controls:** AgentPier shall keep project, account, model, effort, voice, send and keyboard actions reachable as the window narrows.
- **E01-REQ-35 — Provider identity:** AgentPier shall pair each provider logo with its accent from one shared mapping (Claude #E88952, Codex #10B981, GitHub Copilot #9B7BFF).
- **E01-REQ-36 — Selection:** WHEN the selected provider changes before sending, AgentPier shall update only that tab immediately without clearing its draft or sending a message.
- **E01-REQ-37 — Tab identity:** WHEN switching or restoring tabs, AgentPier shall show the theme of each tab’s own provider, independent of model name.
- **E01-REQ-38 — Accent scope:** AgentPier shall apply the accent to the tab dot, active tint and underline, center logo, soft glow, composer border, effort and send controls while keeping neutral surfaces and status colors.
- **E01-REQ-39 — Zoom in:** WHEN Mansour presses ⌘+ or clicks plus, AgentPier shall increase the app scale by one step.
- **E01-REQ-40 — Zoom out:** WHEN Mansour presses ⌘− or clicks minus, AgentPier shall decrease the app scale by one step.
- **E01-REQ-41 — Reset:** WHEN Mansour presses ⌘0, AgentPier shall return to 100% across the app.
- **E01-REQ-42 — Shared scale:** AgentPier shall use the same scale in all current and newly opened app windows, show the current percentage in the workspace and keep controls reachable without losing focus, draft text or terminal input.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Projects with tabs | E01-REQ-01, E01-REQ-02, E01-REQ-03, E01-REQ-04, E01-REQ-05, E01-REQ-06, E01-REQ-17, E01-REQ-21, E01-REQ-23, E01-REQ-24, E01-REQ-25, E01-REQ-26, E01-REQ-27, E01-REQ-28, E01-REQ-31, E01-REQ-32 | INV-5, INV-6 | OKR-1 |
| **S2** | Everything comes back | E01-REQ-07, E01-REQ-08, E01-REQ-13, E01-REQ-18, E01-REQ-19, E01-REQ-20, E01-REQ-22 | INV-1, INV-4, INV-5, INV-6 | OKR-2 |
| **S3** | Conversations continue | E01-REQ-10, E01-REQ-12, E01-REQ-30 | INV-4, INV-5, INV-6, INV-7 | OKR-2 |
| **S4** | Suggested replies | E01-REQ-14, E01-REQ-15, E01-REQ-16 | INV-5, INV-7 | OKR-1 |
| **S5** | New chat matches the approved layout | E01-REQ-33, E01-REQ-34 | INV-5, INV-6 | OKR-1 |
| **S6** | Each tab follows its provider | E01-REQ-35, E01-REQ-36, E01-REQ-37, E01-REQ-38 | INV-1, INV-4, INV-5, INV-6, INV-7 | OKR-1 |
| **S7** | Zoom the whole app with the keyboard | E01-REQ-39, E01-REQ-40, E01-REQ-41, E01-REQ-42 | INV-1, INV-5, INV-6 | OKR-1 |

## Done when

- The three new chat states match the approved frames. Switching providers leaves other tabs unchanged. App-wide zoom works with ⌘+, ⌘− and ⌘0.

- After a forced quit with two projects and several tabs open, every tab and unsent text returns (OKR-2, INV-4).
- A Claude and a Codex conversation each continue after that quit, and nothing runs before Return (INV-7).
- Five working days in a row are possible with all Claude and Codex work in AgentPier (OKR-1, Passable).
- A Claude suggestion can be taken with Tab and sent with Return.
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: a list of past sessions; owner: epic-history-and-resume.
- Non-goal: Codex streaming and approvals; owner: epic-codex-parity.
- Non-goal: Codex suggestions and pasted images; owner: epic-smart-input.
- Non-goal: agents that keep running after the app closes.

## References

- [Claude New Session](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724)
- [Codex New Session](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1780)
- [Copilot New Session](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1836)

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Requirements

## Notes

- Decision: 2026-12-26 — This decision extends the epic PRD. Mansour approved the three New Session frames, per-tab provider themes and app-wide zoom. S5–S7 follow suggested replies because they share the same views. E03 supplies past sessions and E06 supplies live Copilot accounts. Sample rows and model names are examples.

- Decision: 2026-12-26 — The side panel terminal stays beside terminal tabs.
- Decision: 2026-12-26 — Unsent text is saved in a local file, not in preferences.
- Decision: 2026-12-26 — Account sign-in opens in its own window, because the flat session list goes away.
- Decision: 2026-12-26 — Stories run one after another, because all four change the same chat and tab code.
- Decision: 2026-12-26 — S2 and S3 cover only what `main` lacks at 169be51, because session restore landed there first.
- Parked: E01-REQ-09, E01-REQ-11, E01-REQ-29 — already built on `main` at 169be51, so no story builds them. S3 checks that they still work.
- Decision: 2026-12-26 — Earlier Codex messages come from `codex app-server` (`thread/read`). This answers E01-OQ-1.
- Decision: 2026-12-26 — E01-REQ-10 has one exception: a first message that was never answered comes back as unsent text in an unstarted tab, without the stopped mark. Confirmed by Mansour in S3.
- Decision: 2026-12-27 — Each account gets its own colour, which Mansour can change in Settings. Once "Each account has its own colour" (backlog) is built, it replaces the provider colours of E01-REQ-35, E01-REQ-37 and E01-REQ-38. The pairing of provider and logo stays.
- Decision: 2026-12-27 — Main tabs become chats only. Once "Terminals move into side panel tabs" (7.1) is built, it replaces the terminal in E01-REQ-02, E01-REQ-06, E01-REQ-27, and the decision of 2026-12-26 that the side panel terminal stays beside terminal tabs. ⌘W (E01-REQ-26) then closes the side panel tab while the cursor is in the side panel. Stated by Mansour.
- Decision: 2026-12-27 — Once "Tabs look like the tab states design" (backlog) is built, a border in the account's colour replaces the tab dot, active tint and underline of E01-REQ-38. The rest of E01-REQ-38 stays.
