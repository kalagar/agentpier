---
id: 2
type: story
title: "A Claude chat clicks and types on the page"
parent: "epic-agent-browser"
covers: ["E08-REQ-08", "E08-REQ-09", "E08-REQ-10", "E08-REQ-11", "E08-REQ-12", "E08-REQ-13"]
okrs: ["OKR-1"]
invariants: ["INV-2", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [1]
refined: true
hitl: false
risk: high
---

# A Claude chat clicks and types on the page

## Description

A Claude chat can click and type on the page that it opened.

**What the user gets**
- The agent tries a form or a flow of a local app and reports the result.

**Limits**
- It asks first where the chat requires that.
- It works only in its own browser tab.

## Requirements

- **E08-REQ-08 — Ask first:** IF the chat's permission choice does not let the tool run without asking, THEN AgentPier shall show a permission card before the browser action.
- **E08-REQ-09 — Denied:** IF the user denies the card, THEN AgentPier shall leave the page unchanged and tell the agent that the user declined.
- **E08-REQ-10 (OKR-1) — Click:** WHEN the agent asks to click an element, AgentPier shall click that element in its tab.
- **E08-REQ-11 — Type:** WHEN the agent asks to type text in a field, AgentPier shall put that text in the field.
- **E08-REQ-12 — Element gone:** IF the element is no longer on the page, THEN AgentPier shall tell the agent and change nothing.
- **E08-REQ-13 — Passwords:** AgentPier shall not give the agent the value of a password field.

## Invariants & Boundaries

- Binding invariants: `INV-2`, `INV-6`
- Must not change: browsing by hand in the side panel, and the cards of other tools.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E08-REQ-10 | Ask to press a button that changes a counter | The counter changes; the agent reports the new value | Live app |
| E08-REQ-11 | Ask to type a name in a form and send it | The page shows the name | Live app |
| E08-REQ-08, -09 | Manual mode; deny the card for a click | The page is unchanged; the agent says you declined | Live app |
| E08-REQ-12 | Reload a page without the button, then ask to click it | The agent reports that it is gone; nothing changes | Live app |
| E08-REQ-13 | Ask to read a filled sign-in form of a demo app | The password value is not in the answer | Live app |
| INV-2, INV-6 | Chats of two accounts each fill the demo form | Each acts only in its own tab | Live app |

Verify: On a local demo form, a Claude chat fills the form, sends it and reports the confirmation that the tab shows.

## References

- design — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md#browser
- parent — _bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505 (04i Side Panel / Browser)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=13-1582 (Approval Card)

## Notes

- One check beyond the criteria (high risk): in Manual mode, no click or typed text reaches the page before its card is answered.
- Assumption: A page dialog (alert or confirm) must not leave the agent waiting without an answer; settle the behaviour when this story is picked up.
