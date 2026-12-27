---
type: epic
status: done
title: "History and resume"
parent: initiative-desktop-app
covers: ["CAP-4"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md", "_bmad-output/plan-session-restore.md"]
companions: []
after: []
refined: true
risk: medium
---

# History and resume

## Description

Every past Claude and Codex conversation of a project can be found and continued in AgentPier, also one that began in a terminal or in the official apps. The latest ones show under the project in the sidebar, and ⌘K searches all of them. Today only tabs that were still open come back.

## Outcome

Mansour returns to any past conversation of a project from inside AgentPier (OKR-1, Good; OKR-2, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2 |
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

**Past conversations**

- **E03-REQ-01 — Earlier list:** WHEN Mansour selects a project, the sidebar shall list its three latest past conversations under "Earlier".
- **E03-REQ-02 — What a row shows:** Each past conversation shall show its account mark, title and age.
- **E03-REQ-03 — All accounts:** AgentPier shall include the conversations of every configured Claude and Codex account.
- **E03-REQ-04 (OKR-1) — Started anywhere:** AgentPier shall include conversations that began in a terminal, an official app or AgentPier.
- **E03-REQ-05 — Project folder:** AgentPier shall list a conversation only under the project whose folder it ran in.
- **E03-REQ-06 — Left out:** AgentPier shall leave out subagent, archived and empty conversations.
- **E03-REQ-07 (OKR-2) — Closed tabs:** WHEN Mansour closes a tab with a conversation, AgentPier shall list that conversation as a past one.
- **E03-REQ-08 — New tab page:** A tab without a started agent shall list the three latest past conversations under "Continue in" and the project name.
- **E03-REQ-09 — Reopen:** WHEN Mansour opens a past conversation, AgentPier shall open it as a tab with its own account and folder.
- **E03-REQ-10 — Already open:** IF the conversation is open in a tab, THEN AgentPier shall select that tab.
- **E03-REQ-11 — Up to date:** WHEN AgentPier becomes the active app, AgentPier shall update the list of the selected project.
- **E03-REQ-12 — One account fails:** IF the conversations of an account cannot be read, THEN AgentPier shall name that account and show the others.
- **E03-REQ-13 — Titles are not saved:** AgentPier shall not write conversation titles to disk.

**Search**

- **E03-REQ-14 — Open search:** WHEN Mansour presses ⌘K or clicks Search, AgentPier shall open the search palette.
- **E03-REQ-15 — Groups:** The search palette shall group its results into open tabs, past conversations, projects and actions.
- **E03-REQ-16 — Match:** WHEN Mansour types in the palette, AgentPier shall show the entries whose name contains the text.
- **E03-REQ-17 — All projects:** The search palette shall search the past conversations of every project in the sidebar.
- **E03-REQ-18 — Open a result:** WHEN Mansour presses Return on a result, AgentPier shall open it.
- **E03-REQ-19 — Open in a new tab:** WHEN Mansour presses ⌘Return on a past conversation, AgentPier shall open it in a new tab.
- **E03-REQ-20 — Show all:** WHEN Mansour clicks "Show all", AgentPier shall open the palette with all past conversations of that project.
- **E03-REQ-21 — Close search:** WHEN Mansour presses Esc in the palette, AgentPier shall close it without a change.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Past conversations in each project | E03-REQ-01 to E03-REQ-13 | INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7 | OKR-1, OKR-2 |
| **S2** | Find anything with ⌘K | E03-REQ-14 to E03-REQ-21 | INV-1, INV-5, INV-6, INV-7 | OKR-1 |

## Done when

- A Claude and a Codex conversation started last week in a terminal each open in a tab and continue there.
- A closed tab is found again under its project, also after a restart (OKR-2).
- A conversation in another project is found with ⌘K by a word in its title.
- The app stays usable while it reads the lists: Mansour can type and switch tabs.
- No title or message text of a listed conversation is in AgentPier's own files (INV-1).
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: search inside the messages of a conversation.
- Non-goal: renaming, archiving or deleting past conversations.
- Non-goal: cloud conversations that are not on this Mac.
- Non-goal: conversations that Claude or Codex has already deleted. Claude does so after 30 days unless its setting is changed.
- Non-goal: how messages look in a reopened chat; owner: epic-readable-transcript.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E03: History and resume
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, "Earlier" in the sidebar)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session, "Continue in")
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2062 (05 Search Palette)
- plan — _bmad-output/plan-session-restore.md, section Edge cases

## Notes

- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX. Stated by Mansour.
- Decision: 2026-12-26 — The search palette belongs to this epic, because a list of three cannot reach "any past conversation". Confirmed by Mansour, like the next two.
- Decision: 2026-12-26 — "Show all" opens the palette for that project. Figma draws the link but not its target.
- Decision: 2026-12-26 — A conversation belongs to a project only if it ran in exactly that folder. One from a subfolder or a worktree shows when that folder is added as a project.
- Decision: 2026-12-26 — Return on a past conversation uses the tab in front if no agent has started there and it holds no text, and otherwise opens a new tab.
- Decision: 2026-12-26 — A reopened conversation uses its last model and effort if the agent reports them, and otherwise the agent's default.
- Decision: 2026-12-26 — If an account cannot be read, the reason shows as Figma's existing notice.
- Decision: 2026-12-26 — No separate PRD for this epic, because the parent PRD, Figma and the code settle the rest.
- Decision: 2026-12-26 — Two stories, the lists first, because the search needs the code that reads them.
- Decision: 2026-12-27 — A conversation has one tab, and a click on it again selects that tab. So open conversations stay under "Earlier". This replaces the rule in "Past conversations in each project" that left them out.
- Decision: 2026-12-27 — The epic is done, accepted with open items. Four checks with real agents, a slow list and the launcher are still to do; they are in the retrospective and in `deferred-work.md`. Confirmed by Mansour.
- Decision: 2026-12-27 — Once "Terminals move into side panel tabs" (7.1) is built, "New terminal" in the search palette opens a terminal in the side panel, not a main tab.
- Known limit: AgentPier cannot tell reliably that a conversation is open in another app. Two apps would then write to one conversation.
- Checked on this Mac, 2026-12-26: 1,863 Claude conversations, most of them from the Claude desktop app, and about 1,000 from Codex. Reading only the start and end of the 1,853 files of the first Claude account took 1.5 s; about 96% have a title there. Listing Codex took 2 to 6 s.
- Checked: Codex leaves out conversations made with `codex exec` unless asked for them. AgentPier's own Codex chats are such conversations, so it must ask.
