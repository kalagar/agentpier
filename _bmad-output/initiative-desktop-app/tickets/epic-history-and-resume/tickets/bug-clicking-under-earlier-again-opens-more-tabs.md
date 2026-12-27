---
id: 3
type: bug
title: "Clicking under Earlier again opens more tabs"
parent: epic-history-and-resume
covers: ["E03-REQ-01", "E03-REQ-10", "E03-REQ-20"]
invariants: ["INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md"]
after: [1, 2]
refined: true
hitl: false
risk: low
severity: P2
---

# Clicking under Earlier again opens more tabs

## Description

Each click at the same place under "Earlier" opens another tab. A conversation must have one tab, and a click on its row again must select that tab.

## Reproduction

1. Select a project with more than three past conversations.
2. Click the first row under "Earlier" several times, with a short pause between the clicks.

Actual: every click opens a tab. Expected: one tab, which stays selected.

Reported by Mansour from the app. The cause was found by reading the code.

## Cause Hypothesis

The list leaves out conversations that are open in a tab. After a click the row is gone, and the next conversation moves under the pointer. The next click opens that one. The same conversation never opens twice.

## Acceptance Criteria

- **BUG-01 — Row stays:** WHEN Mansour opens a conversation under "Earlier", its row shall stay in its place.
- **BUG-02 — One tab:** WHEN Mansour clicks the row of an open conversation, AgentPier shall select its tab.
- **BUG-03 — Show all:** The palette that "Show all" opens shall also list the project's open conversations.
- **BUG-04 — Regression check:** WHEN the self-check runs, it shall fail if an open conversation is missing from the project's palette or opens a second tab.
- **BUG-05 — No-change proof:** IF the reproduction passes on current code, THEN the implementer shall record the proof in the result file.

Verify: click one row under "Earlier" five times. There is one tab, and the row has not moved.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md, section Past conversations
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, "Earlier" in the sidebar)

## Notes

- Source: Mansour, by voice, 2026-12-27: "Each session should create one tab. And if I click on it again, it shouldn't open any other tab."
- Assumption: "Continue in" on a new tab keeps open conversations too, because it shows the same three rows.
- Assumption: ⌘K without a project still lists an open conversation only under "Open tabs".
- Accepted: 2026-12-27 — Mansour tried the installed fix and confirmed that it works.
