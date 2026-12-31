---
id: 3
type: story
title: "Codex and Copilot chats use the browser"
parent: "epic-agent-browser"
covers: ["E08-REQ-14", "E08-REQ-15"]
okrs: ["OKR-1"]
invariants: ["INV-2", "INV-3", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [2]
refined: true
hitl: false
risk: medium
---

# Codex and Copilot chats use the browser

## Description

Codex and Copilot chats can use the side panel browser as a Claude chat does.

**What the user gets**
- The same page checks with each of the three agents.

**Limits**
- Codex asks first unless it has Full access.
- Copilot asks first unless it has Allow All.
- Gemini is not part of this.

## Requirements

- **E08-REQ-14 (OKR-1) — Codex:** WHEN a Codex chat uses the browser, AgentPier shall behave as in E08-REQ-01 to E08-REQ-13.
- **E08-REQ-15 — Copilot:** WHEN a Copilot chat uses the browser, AgentPier shall behave as in E08-REQ-01 to E08-REQ-13.

## Invariants & Boundaries

- Binding invariants: `INV-2`, `INV-3`, `INV-6`
- Must not change: browsing by hand in the side panel, and the cards of other tools.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E08-REQ-14 | Repeat the demo form check in a Codex chat with Ask for approval | Cards show before the actions; the form is sent | Live app |
| E08-REQ-14 | The same in Full access | The form is sent without a card | Live app |
| E08-REQ-15 | Repeat in a Copilot chat with Manual | Cards show before the actions; the form is sent | Live app |
| E08-REQ-15 | The same with Allow All | The form is sent without a card | Live app |
| INV-2, INV-3 | Run the checks, then compare the agent settings files | No settings file changed | CLI |
| INV-6 | A Codex chat and a Copilot chat each open a page | Each reads only its own tab | Live app |
| E08-REQ-14, -15 | Deny a card; ask for a password value | The page is unchanged; no password value is given | Live app |

Verify: One Codex chat and one Copilot chat each fill the local demo form and report the confirmation.

## References

- design — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md#browser
- parent — _bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505 (04i Side Panel / Browser)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=13-1582 (Approval Card)

## Notes

- Unknown: whether Copilot accepts a tool from AgentPier, as Claude and Codex do. Check this first.
- Copilot has no tool connection from AgentPier yet, so this story builds it.
- Decision: 2026-12-31 — A Codex chat that started before this story gets no browser. Approved by Mansour.
