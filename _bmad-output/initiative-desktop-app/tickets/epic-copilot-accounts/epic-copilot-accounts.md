---
type: epic
title: "Copilot accounts"
parent: initiative-desktop-app
covers: ["CAP-7"]
okrs: []
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: []
after: []
refined: false
risk: medium
---

# Copilot accounts

## Description

A Copilot account is chosen and used like any other account.

## Outcome

A Copilot account is chosen and used like any other account.

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Done when

- a Copilot tab runs beside a Claude tab in one project.

## Boundaries

- Non-goal: work owned by the other epics of this initiative.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E06: Copilot accounts

## Notes

- Parked: Settings are fixed when Copilot's server starts, so each tab may need its own process.
