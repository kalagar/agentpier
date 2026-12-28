---
title: "AgentPier desktop app"
template: prd
version: 1.5.1
status: final
created: "2026-12-26"
updated: "2026-12-28"
sources:
  - ../research-desktop-ux.md
  - ../../../README.md
  - ../../../AGENTS.md
---

# AgentPier desktop app

## Table of Contents
- [Problem and users](#problem-and-users)
- [OKRs](#okrs)
- [Scope and non-goals](#scope-and-non-goals)
- [Invariants](#invariants)
- [Shared nouns and seams](#shared-nouns-and-seams)
- [Journeys](#journeys)
- [Capabilities Matrix](#capabilities-matrix)
- [Epic map](#epic-map)
- [Deferred decisions and risks](#deferred-decisions-and-risks)
- [Assumptions](#assumptions)

## Problem and users
One user: Mansour, on their own Mac. This changes an existing native Swift app; it is not
a new product. They want it as close as possible to the official Claude and Codex desktop apps.

## OKRs
**Objective: AgentPier replaces the official Claude and Codex apps for daily work.**

| ID | Measure | Today | Passable | Good | Excellent | Measured by | Epics |
|---|---|---|---|---|---|---|---|
| OKR-1 | **Daily driver:** working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | E01–E05, E07 |
| OKR-2 | **Nothing lost:** tabs or conversations lost after an accidental close, over the same days | Every tab is lost; conversations survive only in the CLIs' own files | 0 | 0 | 0 | Same tally, plus a forced quit before each release | E01, E03, E07 |

Counter-metric for OKR-1: times a session had to move to a plain terminal because the chat
could not do something.

## Scope and non-goals
**In now**

- Project folders in the sidebar, each with several tabs.
- A main tab is an agent session.
- Each chat has a side panel with any number of tabs: side chat, terminal, changes, browser or MCP.
- Account, model and effort chosen per chat.
- Claude and Codex treated equally, with personal and work accounts.
- Resume after the app closes, and history of past sessions.
- Suggested replies in the chat input: Claude first, then Codex.
- A good-looking zsh terminal inside the app.

**Later**

- Agents that keep running after the app closes: if stop and resume proves too disruptive.
- GitHub Copilot accounts: once Claude and Codex are equal.
- An agent that sees and controls the built-in browser: after the side panel (E08).

**Never**

- Platforms other than the Mac, or users other than the owner.

| Existing product | Decision |
|---|---|
| cmux launcher and installer | Kept working |
| Embedded terminal, "Open in iTerm2", slash command menu | Kept |
| Flat session list | Replaced by projects and tabs |
| Codex through `codex exec` | Replaced by `codex app-server` |

## Invariants
Already rules in this repository ([AGENTS.md](../../../AGENTS.md)):

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain
  items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.

Decided for this work:

- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall
  reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a
  command until Mansour presses Return.

## Shared nouns and seams
| Noun | What it is | Record held by |
|---|---|---|
| Account | One sign-in for a provider, personal or work | `accounts.json`; the login stays with the CLI |
| Project | A folder on this Mac | AgentPier |
| Tab | One open session in a project, in the main area | AgentPier |
| Side panel tab | One side chat, terminal, changes view, browser or MCP list beside a chat; it belongs to that chat | AgentPier |
| Session | One conversation, tied to an account, model and effort | The provider's CLI |

| Seam | What crosses | Other side |
|---|---|---|
| Claude Code CLI | Messages, approvals, suggestions, transcripts | Anthropic |
| Codex app-server | Messages, approvals, session list | OpenAI, marked experimental |
| Copilot CLI | Messages and approvals over Agent Client Protocol | GitHub, public preview |

## Journeys
- **UJ-1 — Morning start:** Mansour opens AgentPier and chooses a project (E01). They pick an
  account, a model and an effort level, and start a chat.
- **UJ-2 — Second line of work:** In the same project they open a new tab with a different
  account or effort and keep working (E01, E02).
- **UJ-3 — Switch projects:** They open project B in the sidebar. Projects A and B each keep
  their own tabs, and they move between them (E01).
- **UJ-4 — Closed by accident:** They reopen the app and continue where they left off (E01, E03).
- **UJ-5 — Into the shell:** They open a good-looking terminal beside the chat (E01, E07).

## Capabilities Matrix
| ID | Capability | Owning Epics | OKRs Moved |
|---|---|---|---|
| CAP-1 | Work in several projects, each with its own tabs | E01 | OKR-1, OKR-2 |
| CAP-2 | Use a terminal beside the agent | E01, E07 | OKR-1 |
| CAP-3 | Use Codex as fully as Claude | E02 | OKR-1 |
| CAP-4 | Return to any past conversation | E01, E03 | OKR-1, OKR-2 |
| CAP-5 | Write the next message with less typing | E01, E04 | OKR-1 |
| CAP-6 | Read long answers and changes comfortably | E05 | OKR-1 |
| CAP-7 | Use a Copilot account | E06 | None yet |
| CAP-8 | Ask, check edits and view pages beside a chat | E07 | OKR-1, OKR-2 |
| CAP-9 | Let the agent use the built-in browser | E08 | None yet |

## Epic map
Build in this order: E01 to E05, then E07, then E06. The place of E08 is not decided. **E01 is first:** everything else sits inside it, and every journey
starts there.

### E01: Projects and tabs
- **Owns:** CAP-1, CAP-2, and the first part of CAP-4 and CAP-5.
- **Delivers:** project folders in the sidebar, session and terminal tabs inside each, all
  restored after a restart, and suggested replies in Claude chats.
- **Check:** force-quit with two projects and several tabs open; all of them return, and each
  conversation can resume.
- **Moves:** OKR-1, OKR-2. **Needs:** nothing.

Saved for this epic:
- Unsent text is saved and comes back with its tab. It is kept in a local file, not in
  preferences (INV-1).
- When the app closes, a running agent stops; its conversation resumes on reopening.
- "Beautiful terminal, actually iTerm, or any zsh project can be satisfying for me."
- Suggested replies come from Claude Code's `--prompt-suggestions`. Some turns get none, and
  each one uses a little of the plan.

### E02: Codex parity
- **Owns:** CAP-3.
- **Delivers:** Codex streams its answers and asks for approval the way Claude does.
- **Check:** the same task in a Claude tab and a Codex tab shows live text and an approval in both.
- **Moves:** OKR-1. **Needs:** E01's tabs.

### E03: History and resume
- **Owns:** the rest of CAP-4.
- **Delivers:** past Claude and Codex sessions listed under their project and reopened as tabs.
- **Check:** a session started last week in the terminal opens in a tab and continues.
- **Moves:** OKR-1, OKR-2. **Needs:** E02 for Codex sessions.

### E04: Smart input
- **Owns:** the rest of CAP-5.
- **Delivers:** suggested replies for Codex, prompt recall, pasted images, file mentions.
- **Check:** each works in both a Claude tab and a Codex tab.
- **Moves:** OKR-1. **Needs:** E02, and an answer to the Codex suggestions question (OQ-1).

### E05: Readable transcript
- **Owns:** CAP-6.
- **Delivers:** proper Markdown and real diffs in the chat.
- **Check:** a long answer with a table, a list and an edited file reads without opening another app.
- **Moves:** OKR-1. **Needs:** nothing.

### E06: Copilot accounts
- **Owns:** CAP-7.
- **Delivers:** Copilot as a third provider, chosen like any other account.
- **Check:** a Copilot tab runs beside a Claude tab in one project.
- **Moves:** none yet. **Needs:** Claude and Codex equal first (E02).

Saved for this epic:
- Settings are fixed when Copilot's server starts, so each tab may need its own process.

### E07: Side panel
- **Owns:** CAP-8, and the rest of CAP-2.
- **Delivers:** side panel tabs for each chat: side chat, terminal, changes and browser, any number of each. Terminals leave the main area. The MCP list joins as one more type through its own backlog story.
- **Check:** two chats each keep their own side panel tabs, with a terminal still running in the one that is not selected.
- **Moves:** OKR-1, OKR-2. **Needs:** E01's tabs, E02 for side chats in Codex, and E05's diffs for the changes tab.
- **Details:** [Side panel PRD](../tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md).

### E08: The agent uses the browser
- **Owns:** CAP-9.
- **Delivers:** the agent sees and clicks the page in a browser tab, under its own permission rules.
- **Check:** not defined yet.
- **Moves:** none yet. **Needs:** E07's browser tab.

## Deferred decisions and risks

| ID | Question | Settled by | Needed |
|---|---|---|---|
| OQ-1 | **Codex suggestions:** how is a predicted reply triggered? | E04 | Before E04 starts |
| OQ-3 | **Copilot accounts:** can personal and work Copilot sign-ins run side by side? | E06 | Before E06 starts |
| OQ-2 | **Claude billing:** does `claude -p` stay inside subscription limits? **Answer:** yes, when signed in with a plan ([Anthropic help centre](https://support.claude.com/en/articles/15036540-use-the-claude-agent-sdk-with-your-claude-plan)) | Mansour | Answered 2026-12-28. Check again if Anthropic resumes the paused billing change |

| Risk | What is being done |
|---|---|
| Codex app-server is experimental and may change | Parser tests from recorded messages in E02 |
| Claude's transcript files are an internal format | Keep reading them in one place, tested, in E03 |

## Assumptions
Drafted by John and not individually confirmed by Mansour:

- The OKR-1 counter-metric (sessions moved to a plain terminal).
- The tables in Shared nouns and seams.
