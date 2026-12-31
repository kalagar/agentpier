---
type: epic
title: "The agent uses the browser"
parent: initiative-desktop-app
covers: ["CAP-9"]
okrs: ["OKR-1"]
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: []
after: []
refined: true
risk: high
---

# The agent uses the browser

## Description

The agent of a chat sees and clicks the page in a browser tab of the side panel, for example to check its own work on a local app. The browser tab itself comes from the epic Side panel.

## Outcome

An agent checks a page in the built-in browser under permission rules that Mansour sets.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2, S3 |

## Invariants

- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.

## Requirements

- **E08-REQ-01 (OKR-1) — Open a page:** WHEN the agent of a chat asks to open a web address, AgentPier shall load it in a browser tab of the side panel.
- **E08-REQ-02 — Read the page:** WHEN the agent asks to read the page, AgentPier shall give it the address, the title, the visible text and the elements that can be clicked or typed in.
- **E08-REQ-03 — See the page:** WHEN the agent asks for a picture of the page, AgentPier shall give it an image of what the tab shows.
- **E08-REQ-04 — Any address:** AgentPier shall let the agent open any http or https address.
- **E08-REQ-05 — Own tab:** AgentPier shall let an agent read and act only in the browser tab that AgentPier opened for its chat.
- **E08-REQ-06 — Visible work:** WHILE an agent uses a browser tab, the user shall be able to see that tab in the side panel.
- **E08-REQ-07 — Page fails:** IF a page does not load, THEN AgentPier shall give the agent the reason that the tab shows.
- **E08-REQ-08 — Ask first:** IF the chat's permission choice does not let the tool run without asking, THEN AgentPier shall show a permission card before the browser action.
- **E08-REQ-09 — Denied:** IF the user denies the card, THEN AgentPier shall leave the page unchanged and tell the agent that the user declined.
- **E08-REQ-10 (OKR-1) — Click:** WHEN the agent asks to click an element, AgentPier shall click that element in its tab.
- **E08-REQ-11 — Type:** WHEN the agent asks to type text in a field, AgentPier shall put that text in the field.
- **E08-REQ-12 — Element gone:** IF the element is no longer on the page, THEN AgentPier shall tell the agent and change nothing.
- **E08-REQ-13 — Passwords:** AgentPier shall not give the agent the value of a password field.
- **E08-REQ-14 (OKR-1) — Codex:** WHEN a Codex chat uses the browser, AgentPier shall behave as in E08-REQ-01 to E08-REQ-13.
- **E08-REQ-15 — Copilot:** WHEN a Copilot chat uses the browser, AgentPier shall behave as in E08-REQ-01 to E08-REQ-13.
- **E08-REQ-16 — Saved logins:** AgentPier shall give an agent's browser tab the saved logins of the side panel browser.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **S1** | A Claude chat looks at a page | E08-REQ-01 to E08-REQ-09, E08-REQ-13, E08-REQ-16 | INV-2, INV-3, INV-5, INV-6 | OKR-1 |
| **S2** | A Claude chat clicks and types on the page | E08-REQ-08 to E08-REQ-13 | INV-2, INV-6 | OKR-1 |
| **S3** | Codex and Copilot chats use the browser | E08-REQ-14, E08-REQ-15 | INV-2, INV-3, INV-6 | OKR-1 |

## Done when

- An agent opens a local page, clicks in it and reports what it sees, within the permission that Mansour gave.

## Boundaries

- Non-goal: a new permission setting or a list of allowed addresses.
- Non-goal: Gemini chats.
- Touch point: the browser tab; owner: epic-side-panel.
- Touch point: the permission card; owner: epic-codex-parity.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E08: The agent uses the browser

## Notes

- Decision: 2026-12-27 — The agent also uses the browser. It is an epic of its own because it needs its own permission rules. Agreed by Mansour.
- Decision: 2026-12-31 — The agent's browser use follows the chat's choice of what it may do without asking. Stated by Mansour.
- Decision: 2026-12-31 — The agent may use the browser on any address. Stated by Mansour.
- Decision: 2026-12-31 — Claude, Codex and Copilot chats all use the browser. Stated by Mansour.
- Decision: 2026-12-31 — The epic moves OKR-1. It is split now, without an epic PRD. Stated by Mansour.
- Decision: 2026-12-31 — Split into three stories, built one after another. Approved by Mansour.
- Decision: 2026-12-31 — No architecture spine; the first story proves the connection. Approved by Mansour with the split.
- Decision: 2026-12-31 — A chat's permission choice applies as follows. Claude: Claude Code decides when to ask. Codex: Full access runs without a card, every other choice asks. Copilot: Allow All runs without a card, every other choice asks. Approved by Mansour.
- Decision: 2026-12-31 — The agent reads and acts only in a tab of its own, never in a tab that the user opened (E08-REQ-05). Approved by Mansour.
- Decision: 2026-12-31 — The agent never receives the value of a password field (E08-REQ-13). Approved by Mansour.
- Decision: 2026-12-31 — Figma draws no state for an agent using the tab, so the tab looks as in frame 62:3505. Approved by Mansour.
- Decision: 2026-12-31 — The agent's tab uses the saved logins of the side panel browser, for chats of every account. Stated by Mansour.
