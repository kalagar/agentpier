---
type: epic
title: "Codex parity"
parent: initiative-desktop-app
covers: ["CAP-3"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md", "_bmad-output/initiative-desktop-app/research-desktop-ux.md"]
companions: []
after: []
refined: true
risk: high
---

# Codex parity

## Description

A Codex tab works like a Claude tab: the answer appears while Codex writes it, and Codex asks before it does something outside the project's limits. Today a Codex answer appears only when it is complete, and Codex never asks. To do this, AgentPier talks to Codex through `codex app-server` instead of `codex exec`.

## Outcome

Mansour uses a Codex tab for the same work as a Claude tab, without moving to a terminal (OKR-1, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements

- **E02-REQ-01 — Live text:** WHILE Codex writes an answer, AgentPier shall show the text as it arrives.
- **E02-REQ-02 — Same choices:** AgentPier shall run each Codex tab with the account, model, effort and folder shown in that tab.
- **E02-REQ-03 — Older conversations:** WHEN Mansour sends a message in a Codex conversation from before this change, AgentPier shall continue that conversation.
- **E02-REQ-04 — Stop:** WHEN Mansour presses Stop, AgentPier shall end the current Codex turn.
- **E02-REQ-05 — After Stop:** WHEN Mansour sends a message after Stop, AgentPier shall continue the same conversation.
- **E02-REQ-06 — Message while working:** WHEN Mansour sends a message while Codex works, AgentPier shall add it to the running turn.
- **E02-REQ-07 — Connection lost:** IF the Codex process ends during a turn, THEN AgentPier shall show the reason in its tab.
- **E02-REQ-08 — Edits in the project:** AgentPier shall let Codex edit files in the project folder without asking.
- **E02-REQ-09 — Ask first:** WHEN Codex requests an approval, AgentPier shall show the approval card in its tab.
- **E02-REQ-10 — Wait for an answer:** WHILE an approval is open, AgentPier shall mark the tab as "Needs you".
- **E02-REQ-11 — Pass on the answer:** WHEN Mansour chooses Allow, Always Allow or Deny, AgentPier shall send that choice to Codex.
- **E02-REQ-12 — Always Allow:** WHEN Mansour chooses Always Allow, AgentPier shall limit the approval to the running Codex session.
- **E02-REQ-13 — Questions:** WHEN Codex asks a question with choices, AgentPier shall show the question card in its tab.
- **E02-REQ-14 — Unknown request:** IF Codex sends a request that AgentPier does not support, THEN AgentPier shall refuse it.
- **E02-REQ-15 — Permission note:** AgentPier shall show "Codex can edit files in this project without asking" below the message box of a Codex tab.
- **E02-REQ-16 (OKR-1) — Days used:** WHEN Mansour sends the first message of a day in a Codex tab, AgentPier shall log the date.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Codex answers live | E02-REQ-01, E02-REQ-02, E02-REQ-03, E02-REQ-04, E02-REQ-05, E02-REQ-06, E02-REQ-07, E02-REQ-16 | INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7 | OKR-1 |
| **S2** | Codex asks first | E02-REQ-08, E02-REQ-09, E02-REQ-10, E02-REQ-11, E02-REQ-12, E02-REQ-13, E02-REQ-14, E02-REQ-15 | INV-2, INV-3, INV-6 | OKR-1 |

## Done when

- The same task in a Claude tab and a Codex tab shows live text and an approval in both.
- A denied command does not run.
- A Codex conversation started before this change continues in its tab after a restart, and nothing runs before Return (INV-7).
- Both Codex accounts work side by side, each under its own sign-in (INV-6).
- Ten working days in a row are possible with all Codex work in AgentPier (OKR-1, Good).
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: a list of past Codex sessions; owner: epic-history-and-resume.
- Non-goal: Codex suggestions, pasted images and file mentions; owner: epic-smart-input.
- Non-goal: tables, code blocks and diffs as Figma draws them; owner: epic-readable-transcript.
- Non-goal: a setting for how much Codex may do without asking.
- Touch point: Codex sessions in cmux — unchanged; the launcher keeps starting the Codex CLI.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E02: Codex parity
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-367 (Question Card)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, section Technology

## Notes

- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX. Stated by Mansour.
- Decision: 2026-12-26 — Codex edits files and runs commands inside the project's limits without asking, and asks before anything beyond them, such as network access or files elsewhere. Figma's permission note fits this. Confirmed by Mansour, like the next two.
- Decision: 2026-12-26 — Always Allow lasts for the running Codex session. A lasting rule would make Codex change its own settings.
- Decision: 2026-12-26 — A message sent while Codex works joins the running turn, as in the Codex app. Figma does not draw this case.
- Decision: 2026-12-26 — No separate PRD for this epic, because the parent PRD, Figma and the code settle the rest.
- Decision: 2026-12-26 — Two stories in one lane, live text first, because both change how AgentPier talks to Codex and approvals need that connection.
- Checked: `codex app-server` in codex-cli 0.180.0 lists live text, approvals, questions, stop, resume and messages to a running turn in its schema. Not tried with a real conversation. The interface is marked experimental.
