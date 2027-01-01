---
type: initiative
title: "AgentPier replaces the official Claude and Codex apps for daily work"
okrs: ["OKR-1", "OKR-2"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md", "_bmad-output/initiative-desktop-app/research-desktop-ux.md"]
companions: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
risk: medium
---

# AgentPier replaces the official Claude and Codex apps for daily work

## Description

AgentPier becomes a native Mac app where one person runs Claude and Codex across several projects, each with its own tabs. It grows from the app that exists today.

## Outcome

Mansour does all daily Claude and Codex work in AgentPier and loses nothing when the app closes.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Children |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | E01 to E05, E07, E10 |
| OKR-2 | Tabs or conversations lost after an accidental close, over the same days | Every tab is lost | 0 | 0 | 0 | Same tally, plus a forced quit before each release | E01, E03, E07, E10 |

## Capabilities

| ID | Capability / Workstream | Owning Children | OKRs Moved |
|---|---|---|---|
| CAP-1 | Work in several projects, each with its own tabs | E01 | OKR-1, OKR-2 |
| CAP-2 | Use a terminal beside the agent | E01, E07 | OKR-1 |
| CAP-3 | Use Codex as fully as Claude | E02, E09 | OKR-1 |
| CAP-4 | Return to any past conversation | E01, E03 | OKR-1, OKR-2 |
| CAP-5 | Write the next message with less typing | E01, E04, E09 | OKR-1 |
| CAP-6 | Read long answers and changes comfortably | E05 | OKR-1 |
| CAP-7 | Use a Copilot account | E06 | None yet |
| CAP-8 | Ask, check edits and view pages beside a chat | E07 | OKR-1, OKR-2 |
| CAP-9 | Let the agent use the built-in browser | E08 | None yet |
| CAP-10 | Choose a native theme without losing work | E10 | OKR-1, OKR-2 |
| CAP-11 | Dictate a message with a speech engine of your choice, including TinyASR | E11 | OKR-1 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Done when

- Ten working days in a row pass with all Claude and Codex work done in AgentPier (OKR-1, Good).
- No tab or conversation is lost over those days, and none after a forced quit (OKR-2, INV-4).
- Every capability except Copilot and the agent's use of the browser works in both a Claude tab and a Codex tab.
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: platforms other than the Mac (version 2 covers them), or users other than the owner.
- Non-goal: agents that keep running after the app closes.

## References

- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section Epic map
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md

## Notes

- Decision: 2026-12-26 — Build order is E01 to E06, with Claude's suggested replies in E01.
- Decision: 2026-12-27 — The side panel (E07) is built after E05 and before Copilot accounts (E06). The place of E08 is not decided. Stated by Mansour.
- Decision: 2026-12-27 — Main tabs are chats only. Terminals, changes, browser, side chats and the MCP list are tabs of the right side panel, any number per chat. This ends the boundary on new right sidebar panels. Stated by Mansour.
- Decision: 2026-12-26 — When the app closes, a running agent stops and its conversation can resume.
- Decision: 2026-12-27 — "Codex cards are safe to answer" (E02) is built before the open stories of E01. "New chat matches the approved layout" follows.
- Decision: 2026-12-27 — INV-2 and INV-3 forbid AgentPier to write the agents' files itself. For MCP servers turned on or off by Mansour, it may ask the CLI to save the choice (backlog story "Control MCP servers from a chat"). Stated by Mansour.
- Decision: 2026-12-27 — Past conversations of worktree chats show under their main project (backlog story "See the branch and turn worktrees on or off"). Stated by Mansour.
- Decision: 2026-12-28 — `claude -p` counts against the normal subscription limits when signed in with a plan (Anthropic help centre, https://support.claude.com/en/articles/15036540-use-the-claude-agent-sdk-with-your-claude-plan). Check again if Anthropic resumes the paused billing change. Approved by Mansour.
- Decision: 2026-12-28 — This initiative and all tickets in `_bmad-output/backlog/` are version 1, open ones included. Tag `v1.0` marks the code finished by this date. Version 2 is the terminal app (`_bmad-output/initiative-terminal-app/`) and version 3 an Electron app. This Mac app is kept until version 3. Stated by Mansour.
- Decision: 2027-01-01 — TinyASR is added as a dictation choice (E11). Stated by Mansour.
- Open question: How are Codex suggestions triggered? Likely answer: the experimental request `thread/prediction/request`, sent after each turn. Not tried yet; the first story of E04 tests it.
