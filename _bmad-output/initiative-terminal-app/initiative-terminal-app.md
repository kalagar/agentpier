---
type: initiative
title: "AgentPier runs in any terminal"
version: 2
okrs: ["OKR-1", "OKR-2"]
sources: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
companions: []
risk: high
---

# AgentPier runs in any terminal

## Description

Version 2 of AgentPier is a terminal app for macOS, Linux and Windows. It looks like an Oh My Zsh terminal with a left panel, a chat and a right panel. The Mac app of version 1 stays in use beside it until version 3, the Electron app.

## Outcome

Mansour does daily Claude and Codex work in AgentPier from the terminal of any of his Mac, Linux and Windows computers.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Children |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in the terminal app | 0 | 5 | 10 | 30 | A daily tally by Mansour, read weekly | E01 to E06 |
| OKR-2 | Operating systems where install, a Claude chat, a Codex chat and an approval all work | 0 | 3 | 3 | 3 | One check on each of macOS, Linux and Windows before each release | E01, E02 |

## Capabilities

| ID | Capability / Workstream | Owning Children | OKRs Moved |
|---|---|---|---|
| CAP-1 | Install AgentPier with one command and chat with Claude in any terminal on macOS, Linux and Windows | E01 | OKR-1, OKR-2 |
| CAP-2 | Use Codex as fully as Claude, with several accounts of each | E02 | OKR-1, OKR-2 |
| CAP-3 | Work in several projects and return to any past chat | E03 | OKR-1 |
| CAP-4 | See changes and use a shell in the right panel | E04 | OKR-1 |
| CAP-5 | Find any command and write messages with less typing | E05 | OKR-1 |
| CAP-6 | Manage settings and see the usage of each account | E06 | OKR-1 |

## Invariants

- **INV-1 — Mac app stays:** Every epic shall leave the version 1 Mac app, its installer and the cmux launcher working.
- **INV-2 — One core, many screens:** The code that runs agents, chats, accounts and approvals shall not depend on terminal display code, so that version 3 can use it unchanged.
- **INV-3 — Three systems:** Every epic shall work on macOS, Linux and Windows before it is done.
- **INV-4 — Ask first:** A new chat shall ask before it edits files or runs commands, until Mansour chooses otherwise for that chat.
- **INV-5 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-6 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-7 — Right account, right folder:** A chat shall run only under the account and folder that it shows.
- **INV-8 — Close is safe:** IF the terminal closes while an agent is working, THEN AgentPier shall offer to resume that chat at the next start.

## Done when

- Ten working days in a row pass with all Claude and Codex work done in the terminal app (OKR-1, Good).
- One install command, a Claude chat, a Codex chat and an approval work on macOS, Linux and Windows (OKR-2, INV-3).
- The version 1 Mac app still builds and passes its self-check (INV-1).
- A check shows that the core has no dependency on terminal display code (INV-2).

## Boundaries

- Non-goal: a web page inside the terminal. A page opens in the normal browser.
- Non-goal: the Electron app. It is version 3.
- Non-goal: moving the open version 1 tickets here. They stay with the Mac app.
- Touch point: Claude Code and Codex CLIs — AgentPier runs the installed tools; owner: E01, E02.

## References

- design — https://stitch.google.com/projects/13054764483836434486 (six screens)
- initiative — _bmad-output/initiative-desktop-app/initiative-desktop-app.md (version 1)

## Notes

- Decision: 2026-12-28 — Version 1 is the Mac app, version 2 the terminal app, version 3 the Electron app. The Mac app is kept until version 3. Stated by Mansour.
- Decision: 2026-12-28 — Open tickets of the Mac app stay in version 1. Version 2 has a new backlog. Stated by Mansour.
- Assumption: The Mac app stays in `composer/` unchanged, and version 2 gets its own folder in this repository.
- Assumption: The two OKRs and their bands are adapted from version 1. Mansour has not confirmed them.
- Open question: Is the core T3 Code with a fork of t3tui, or our own? Recommended: the fork. On 2026-12-28 t3tui 0.1.0 worked with T3 Code 0.1.18 on this Mac for Claude, Codex, approvals, diffs and a shell. Windows, Linux, two accounts and a build from source were not tested. Owner: Mansour, before E01.
- Open question: Must a chat started in the Mac app open in the terminal app, and the other way round? No import of Claude or Codex chats was found in T3 Code. Owner: Mansour, before E03.
- Open question: Which Windows and Linux versions and terminals must work? On Windows 10 the mouse does not reach the shell in the right panel. Owner: Mansour, before E01.
