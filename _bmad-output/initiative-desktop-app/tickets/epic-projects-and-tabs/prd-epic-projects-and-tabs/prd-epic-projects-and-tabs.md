---
title: "Projects and tabs"
template: prd-epic
version: 1.2.0
status: final
created: "2026-12-26"
updated: "2026-12-26"
sources:
  - ../../../prd-desktop-app/prd-desktop-app.md
  - ../../../research-desktop-ux.md
  - ../../../../../composer/Sources/AgentPier/Workspace
---

# Projects and tabs

## Table of Contents
- [Context](#context)
- [Journeys and flows](#journeys-and-flows)
- [Rules, edge cases and failure modes](#rules-edge-cases-and-failure-modes)
- [Requirements](#requirements)
- [Instrumentation](#instrumentation)
- [Seams](#seams)
- [Changes to the parent](#changes-to-the-parent)
- [Chunky story slice map](#chunky-story-slice-map)
- [Open questions](#open-questions)

## Context
Parent: [AgentPier desktop app, E01](../../../prd-desktop-app/prd-desktop-app.md#e01-projects-and-tabs).

**Objective:** Mansour works in several projects with several tabs each, and closing the app
loses nothing.

- **Owns:** CAP-1, CAP-2, and the first part of CAP-4 and CAP-5.
- **Moves:** nothing lost (OKR-2 → Good), daily driver (OKR-1 → Passable).
- **Bound by:** no stored prompts (INV-1), close is safe (INV-4), launcher keeps working (INV-5),
  right account, right folder (INV-6), resume waits for you (INV-7).
- **Out:** a list of past sessions (E03), Codex streaming and approvals (E02), Codex suggestions
  and image paste (E04), new Markdown rendering (E05), Copilot (E06).

**Already in the app:** account, model, effort and project pickers; Claude and Codex chat; one
terminal per project in the side panel; a warning before quitting while an agent works.

**Built on `main` since this PRD was written (169be51):** started chats come back after a restart,
show their earlier messages (E01-REQ-09) and continue the same conversation (E01-REQ-11), and
quitting stops every agent (E01-REQ-29). Found by reading the code, not by running it.

## Journeys and flows
### E01-UJ-1: Two lines of work in one project
1. Mansour adds `agentpier` to the sidebar and opens it (E01-REQ-01).
2. They start a chat with Claude Personal at high effort (E01-REQ-03).
3. They open a second tab, choose Claude Work at medium effort, and start another chat (E01-REQ-02, E01-REQ-03).
4. The first tab shows that its agent finished while they were away (E01-REQ-05).

### E01-UJ-2: Switch projects
1. They open `subtrack` in the sidebar. Its own tabs appear, and the last used one is selected (E01-REQ-04).
2. They go back to `agentpier`. Its agents kept working (E01-REQ-04).

### E01-UJ-3: Closed by accident
1. The app closes while a Claude agent works in one tab and half a message sits in another.
2. They reopen it. Both projects, all tabs and the half-written message are back (E01-REQ-07, E01-REQ-08).
3. The Claude tab shows the earlier conversation and says the agent was stopped (E01-REQ-09, E01-REQ-10).
4. They type "continue" and press Return. The same conversation goes on (E01-REQ-11).

### E01-UJ-4: Into the shell
1. They open a terminal tab. It starts in the project folder (E01-REQ-06).

### E01-UJ-5: Take the suggestion
1. Claude finishes. The empty input shows "run the tests" in grey (E01-REQ-14).
2. They press Tab, edit the text, and press Return (E01-REQ-15).

## Rules, edge cases and failure modes
| Case | What happens |
|---|---|
| Account, model or effort after the first message | Fixed for that tab; open a new tab to change it |
| New tab | Starts with the project's last used account, model and effort |
| Remove a project | One warning, then its tabs close; the folder and conversations stay on disk |
| Side panel terminal (⌘J) | Stays, for quick commands beside a chat; terminal tabs are for longer work |
| ⌘W | Closes the tab, not the window; warns only while an agent works |
| Tab closed by mistake | ⇧⌘T reopens it with its conversation |
| Restored terminal tab | A fresh shell in the same folder; old output and running commands are gone |
| Restored chat tab | Nothing is sent and no conversation resumes until Return is pressed; the helper that lists slash commands may run |
| Agent left running by a crash | It is ended before its conversation resumes |
| "Stopped" on a tab | Mansour pressed Stop, the agent process ended, or the app closed while it worked |
| Project of a tab | Fixed to the project that owns the tab; the desktop app hides the project picker there, the cmux launcher keeps it |
| Account sign-in | Opens in its own window; it is not a tab and is never restored |
| Quit with only a draft | No warning, because the draft is saved |
| Project folder moved or deleted | Tabs stay, marked "folder not found"; nothing runs |
| Account no longer configured or signed out | The tab stays readable and names the missing account |
| Conversation cannot be resumed | The tab says why and offers a new chat; the draft stays |
| Saved state cannot be read | The app sets the damaged file aside and starts empty |
| No suggestion arrives | The normal placeholder stays |

## Requirements
**Projects and tabs**

- **E01-REQ-01 — Project list:** The sidebar shall list each project that Mansour added.
- **E01-REQ-02 — Open a tab:** WHEN Mansour opens a tab, AgentPier shall offer an agent session or a terminal.
- **E01-REQ-03 — Choices per tab:** AgentPier shall run each session with the account, model and effort chosen in its tab.
- **E01-REQ-04 — Own tabs:** WHEN Mansour selects a project, AgentPier shall show only the tabs of that project.
- **E01-REQ-05 — Tab status:** Each session tab shall show one state: working, needs an answer, finished unread, idle or stopped.
- **E01-REQ-23 — Remove a project:** WHEN Mansour confirms the removal of a project, AgentPier shall close its tabs.
- **E01-REQ-24 — Files stay:** WHEN AgentPier removes a project, AgentPier shall leave its folder and conversations on disk.
- **E01-REQ-25 — Starting choices:** WHEN Mansour opens a session tab, AgentPier shall preselect the last account, model and effort used in that project.
- **E01-REQ-26 — Close shortcut:** WHEN Mansour presses ⌘W, AgentPier shall close the selected tab.
- **E01-REQ-27 — Side panel terminal:** AgentPier shall keep one side panel terminal per project, separate from terminal tabs.
- **E01-REQ-31 — Sign-in window:** WHEN Mansour signs in to an account, AgentPier shall open the sign-in in its own window.
- **E01-REQ-32 — Fixed project:** AgentPier shall run each tab only in the project that owns the tab.
- **E01-REQ-06 — Terminal tab:** WHEN Mansour opens a terminal tab, AgentPier shall start their login shell in the project folder.

**Nothing lost**

- **E01-REQ-07 — Restore:** WHEN AgentPier opens, AgentPier shall restore the projects, tabs, tab order and selection from the last run.
- **E01-REQ-08 — Unsent text:** WHEN AgentPier opens, AgentPier shall restore the saved unsent text of each tab.
- **E01-REQ-22 — Save as you type:** WHEN Mansour stops typing for one second, AgentPier shall save the unsent text of that tab.
- **E01-REQ-09 — Conversation back:** WHEN Mansour selects a restored session tab, AgentPier shall show its earlier messages.
- **E01-REQ-29 — Stop on quit:** WHEN AgentPier quits, AgentPier shall stop every running agent.
- **E01-REQ-30 — Leftover agent:** IF an agent from the last run is still running, THEN AgentPier shall end it before resuming its conversation.
- **E01-REQ-10 — Stopped notice:** IF the app closed while an agent was working, THEN AgentPier shall mark that tab as stopped.
- **E01-REQ-11 — Continue:** WHEN Mansour sends a message in a restored tab, AgentPier shall continue the same conversation.
- **E01-REQ-12 — Resume fails:** IF a conversation cannot be resumed, THEN AgentPier shall show the reason in its tab.
- **E01-REQ-13 — Damaged state:** IF the saved state cannot be read, THEN AgentPier shall keep the damaged file under another name.

**Suggested replies**

- **E01-REQ-14 — Show:** WHEN Claude sends a suggestion and the input is empty, AgentPier shall show the suggestion as grey text in the input.
- **E01-REQ-15 — Accept:** WHEN Mansour presses Tab on a shown suggestion, AgentPier shall place the text in the input without sending it.
- **E01-REQ-16 — Dismiss:** WHEN Mansour types another character, AgentPier shall remove the suggestion.

**Edge cases**

- **E01-REQ-17 — Missing folder:** IF a project folder does not exist, THEN AgentPier shall refuse to start an agent or shell in its tabs.
- **E01-REQ-18 — Missing account:** IF the account of a tab is not configured, THEN AgentPier shall refuse to run that tab under another account.
- **E01-REQ-28 — Warn while working:** IF Mansour closes a tab or the app while an agent is working, THEN AgentPier shall ask for confirmation.
- **E01-REQ-19 — Reopen a tab:** WHEN Mansour presses ⇧⌘T, AgentPier shall reopen the last closed tab.

**Measures**

- **E01-REQ-20 (OKR-2) — Restore count:** WHEN AgentPier opens, AgentPier shall log how many saved tabs it restored and how many failed.
- **E01-REQ-21 (OKR-1) — Days used:** WHEN Mansour sends the first message of a day, AgentPier shall log the date.

## Instrumentation
| Measure | Read from | Read by |
|---|---|---|
| Nothing lost (OKR-2) | The restore log, plus one forced quit before each release | Mansour, weekly |
| Daily driver (OKR-1) | The days log, minus days they opened an official app | Mansour, weekly |

## Seams
| Other side | What this epic needs | When it is unavailable |
|---|---|---|
| Claude Code CLI | Resume by session ID, earlier messages, suggestions | The tab shows the error and keeps the draft |
| Codex CLI | Resume by thread ID, earlier messages | The same |
| E02 Codex parity | Nothing; it later replaces how Codex tabs run | Codex tabs keep today's limits |
| E03 History | Offers the code that reads earlier messages | — |

## Changes to the parent
README says prompts are "never stored". Saved unsent text makes that untrue, so the README
line changes with this epic. The parent PRD needs no change.

## Chunky story slice map
Build in this order.

| Story | Outcome | Journeys |
|---|---|---|
| S1 Projects with tabs | Several projects, each with session and terminal tabs | E01-UJ-1, E01-UJ-2, E01-UJ-4 |
| S2 Everything comes back | Unstarted tabs, terminal tabs, projects and unsent text also survive any close | E01-UJ-3 |
| S3 Conversations continue | After a crash, stopped work is marked and leftover agents end; a failed resume offers a new chat | E01-UJ-3 |
| S4 Suggested replies | Claude's suggestion appears; Tab takes it | E01-UJ-5 |

**Coverage**

| Item | Story |
|---|---|
| Project list, E01-REQ-01 | S1 |
| Open a tab, E01-REQ-02 | S1 |
| Choices per tab, E01-REQ-03 | S1 |
| Own tabs, E01-REQ-04 | S1 |
| Tab status, E01-REQ-05 | S1 |
| Terminal tab, E01-REQ-06 | S1 |
| Restore, E01-REQ-07 | S2 |
| Unsent text, E01-REQ-08 | S2 |
| Conversation back, E01-REQ-09 | Already built; S3 checks it |
| Stopped notice, E01-REQ-10 | S3 |
| Continue, E01-REQ-11 | Already built; S3 checks it |
| Resume fails, E01-REQ-12 | S3 |
| Damaged state, E01-REQ-13 | S2 |
| Show, E01-REQ-14 | S4 |
| Accept, E01-REQ-15 | S4 |
| Dismiss, E01-REQ-16 | S4 |
| Missing folder, E01-REQ-17 | S1 |
| Missing account, E01-REQ-18 | S2 |
| Reopen a tab, E01-REQ-19 | S2 |
| Restore count, E01-REQ-20 (OKR-2) | S2 |
| Days used, E01-REQ-21 (OKR-1) | S1 |
| Save as you type, E01-REQ-22 | S2 |
| Remove a project, E01-REQ-23 | S1 |
| Files stay, E01-REQ-24 | S1 |
| Starting choices, E01-REQ-25 | S1 |
| Close shortcut, E01-REQ-26 | S1 |
| Side panel terminal, E01-REQ-27 | S1 |
| Warn while working, E01-REQ-28 | S1 |
| Stop on quit, E01-REQ-29 | Already built; S3 checks it |
| Leftover agent, E01-REQ-30 | S3 |
| Sign-in window, E01-REQ-31 | S1 |
| Fixed project, E01-REQ-32 | S1 |
| No stored prompts, INV-1 | S2 |
| Close is safe, INV-4 | S2, S3 |
| Launcher keeps working, INV-5 | S1 to S4 |
| Right account, right folder, INV-6 | S1, S2, S3 |
| Resume waits for you, INV-7 | S3 |

## Open questions
None open.

| ID | Question | Answer |
|---|---|---|
| E01-OQ-1 | **Codex messages:** what is the best source for a restored Codex tab, `codex app-server` or its session files? | `codex app-server` (`thread/read`), as `main` already does. Settled 2026-12-26. |
