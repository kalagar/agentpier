---
type: epic
title: "The agent uses the browser"
parent: initiative-desktop-app
covers: ["CAP-9"]
okrs: []
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: []
after: []
refined: false
risk: high
---

# The agent uses the browser

## Description

The agent of a chat sees and clicks the page in a browser tab of the side panel, for example to check its own work on a local app. The browser tab itself comes from the epic Side panel.

## Outcome

An agent checks a page in the built-in browser under permission rules that Mansour sets.

## Invariants

- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.

## Done when

- An agent opens a local page, clicks in it and reports what it sees, within the permission that Mansour gave.

## Boundaries

- Touch point: the browser tab; owner: epic-side-panel.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E08: The agent uses the browser

## Notes

- Decision: 2026-12-27 — The agent also uses the browser. It is an epic of its own because it needs its own permission rules. Agreed by Mansour.
- Open question: What may the agent do on a page without asking, and on which addresses? Owner: Mansour, with John, before this epic is refined.
- Open question: When is it built? Owner: Mansour.
- Open question: Which OKR does it move? The initiative PRD names none yet. Owner: Mansour, with John.
