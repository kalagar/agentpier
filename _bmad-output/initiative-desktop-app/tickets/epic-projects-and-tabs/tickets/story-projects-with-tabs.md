---
id: 1
type: story
title: "Projects with tabs"
parent: epic-projects-and-tabs
covers: ["E01-REQ-01", "E01-REQ-02", "E01-REQ-03", "E01-REQ-04", "E01-REQ-05", "E01-REQ-06", "E01-REQ-17", "E01-REQ-21", "E01-REQ-23", "E01-REQ-24", "E01-REQ-25", "E01-REQ-26", "E01-REQ-27", "E01-REQ-28", "E01-REQ-31", "E01-REQ-32"]
okrs: ["OKR-1"]
invariants: ["INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
after: []
refined: true
hitl: false
risk: medium
---

# Projects with tabs

## Description

The sidebar lists projects instead of a flat list of sessions, and each project has its own row of tabs.

- **Tabs:** a tab is an agent session or a terminal. Account, model and effort are chosen before the first message and stay fixed after it.
- **Switching:** agents keep working while another tab or project is in front. Each session tab shows its state.
- **Closing:** ⌘W closes the tab, not the window. Removing a project closes its tabs after one warning and leaves the folder and conversations on disk.
- **Side panel:** the existing terminal beside the chat (⌘J) stays.
- **Project per tab:** a tab always runs in the project that owns it, so the desktop app shows no project picker inside a tab.
- **Sign-in:** opens in its own window instead of as a session.

## Requirements

- **E01-REQ-01 — Project list:** The sidebar shall list each project that Mansour added.
- **E01-REQ-02 — Open a tab:** WHEN Mansour opens a tab, AgentPier shall offer an agent session or a terminal.
- **E01-REQ-03 — Choices per tab:** AgentPier shall run each session with the account, model and effort chosen in its tab.
- **E01-REQ-04 — Own tabs:** WHEN Mansour selects a project, AgentPier shall show only the tabs of that project.
- **E01-REQ-05 — Tab status:** Each session tab shall show one state: working, needs an answer, finished unread, idle or stopped.
- **E01-REQ-06 — Terminal tab:** WHEN Mansour opens a terminal tab, AgentPier shall start their login shell in the project folder.
- **E01-REQ-17 — Missing folder:** IF a project folder does not exist, THEN AgentPier shall refuse to start an agent or shell in its tabs.
- **E01-REQ-21 (OKR-1) — Days used:** WHEN Mansour sends the first message of a day, AgentPier shall log the date.
- **E01-REQ-23 — Remove a project:** WHEN Mansour confirms the removal of a project, AgentPier shall close its tabs.
- **E01-REQ-24 — Files stay:** WHEN AgentPier removes a project, AgentPier shall leave its folder and conversations on disk.
- **E01-REQ-25 — Starting choices:** WHEN Mansour opens a session tab, AgentPier shall preselect the last account, model and effort used in that project.
- **E01-REQ-26 — Close shortcut:** WHEN Mansour presses ⌘W, AgentPier shall close the selected tab.
- **E01-REQ-27 — Side panel terminal:** AgentPier shall keep one side panel terminal per project, separate from terminal tabs.
- **E01-REQ-28 — Warn while working:** IF Mansour closes a tab or the app while an agent is working, THEN AgentPier shall ask for confirmation.
- **E01-REQ-31 — Sign-in window:** WHEN Mansour signs in to an account, AgentPier shall open the sign-in in its own window.
- **E01-REQ-32 — Fixed project:** AgentPier shall run each tab only in the project that owns the tab.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: The cmux launcher window and the `--cli` mode; the "Open in iTerm2" button; the slash command menu; the warnings before unsent text is lost, on quit and on closing a tab.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-01 | Add two folders | Both appear in the sidebar | By hand in the app |
| E01-REQ-02 | Open a new tab | A session or a terminal can be chosen | By hand in the app |
| E01-REQ-03 | Two tabs, two Claude accounts, different effort | Each reply comes from the account, model and effort of its tab | By hand in the app |
| E01-REQ-04 | Switch from project A to B and back | Only the selected project's tabs show; A's agent kept working | By hand in the app |
| E01-REQ-05 | In a Claude tab, let an agent work, ask and finish, then press Stop during a turn | The tab shows each state, and "finished unread" until opened | By hand in the app |
| E01-REQ-06 | Open a terminal tab and run `pwd` | The project folder is printed | By hand in the app |
| E01-REQ-17 | Rename the project folder in Finder, then send a message | Nothing starts; the tab says the folder was not found | By hand in the app |
| E01-REQ-21 | Send two messages on one day | The days log holds that date once | By hand in the app |
| E01-REQ-23 | Remove a project and confirm | Its tabs close | By hand in the app |
| E01-REQ-24 | Look at the folder and conversations after removal | Both are still on disk | By hand in the app |
| E01-REQ-25 | Open a new session tab in a used project | The last account, model and effort are preselected | By hand in the app |
| E01-REQ-26 | Press ⌘W with two tabs open | One tab closes; the window stays | By hand in the app |
| E01-REQ-27 | Press ⌘J beside a terminal tab | The side panel has its own shell | By hand in the app |
| E01-REQ-28 | Close a working tab, then quit with an agent working | Both ask for confirmation | By hand in the app |
| E01-REQ-31 | Settings, Sign in | A separate window opens and no project or tab is added | By hand in the app |
| E01-REQ-32 | Look for a project picker in a new tab | There is none; the session runs in the tab's project | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-6 | Compare the account and folder in the tab with the running process | They match | By hand |

Verify: Open two projects with a Claude tab, a Codex tab and a terminal tab between them, switch back and forth, and see each keep its own tabs and keep working.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes

## Notes

- Decision: 2026-12-26 — The days log sits in `~/.config/session-composer/`; the builder records its file name here.
- Open question: Should the cmux launcher open while the desktop app is running? Today it only brings the app to the front, and this story keeps that. Owner: Mansour.
