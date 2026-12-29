---
id: 23
type: story
title: "Open the project in VS Code or Finder"
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "composer/Sources/AgentPier/Workspace/WorkspaceView.swift", "composer/Sources/AgentPier/Workspace/SidePanel.swift"]
after: []
refined: true
hitl: false
risk: low
---

# Open the project in VS Code or Finder

## Description

A vertical three-dots button at the end of the chat tab header opens a menu that opens the selected project's folder in VS Code or Finder, in both themes.

## Requirements

- **REQ-01 — Button:** WHILE the selected project's folder exists, AgentPier shall show a ⋮ button in the chat tab header, before the side panel button.
- **REQ-02 — Menu:** WHEN Mansour presses ⋮, AgentPier shall show "Open in VS Code" and "Open in Finder", each with the app's own icon. Terminal writes them in lower case.
- **REQ-03 — Installed apps:** IF VS Code is not installed, THEN AgentPier shall leave its row out.
- **REQ-04 — Open:** WHEN Mansour picks a row, AgentPier shall open the project folder in that app and close the menu.
- **REQ-05 — Close:** WHEN Mansour presses Escape, clicks outside or changes chat, AgentPier shall close the menu and open nothing.
- **REQ-06 — Keyboard:** WHILE the menu is open, arrows and Return shall pick a row, as in the side panel's new tab menu.
- **REQ-07 — Failure:** IF the app cannot open the folder, THEN AgentPier shall show the system's error.

## Invariants & Boundaries

- Binding invariant: `INV-5` (Launcher keeps working).
- Only VS Code and Finder. No setting, no other apps, no keyboard shortcut.
- With no project, or a missing folder, there is no button.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-02 | Open a project in each theme, side panel open and closed | ⋮ sits in the header and its menu matches Figma | By hand in the app |
| REQ-03 | Look up apps with VS Code absent | Only Finder is offered | Self-check |
| REQ-04 | Pick each row | The project folder opens in that app | By hand in the app |
| REQ-05, REQ-06 | Escape, outside click, tab change, arrows and Return | The menu behaves as described | By hand in the app |

## References

- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=98-4468 (Default)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=98-4766 (Terminal)

## Notes

- Source: Mansour, 2026-12-29: "only vscode and finder should be in the list and I think we can do it in a vertical three dots menue".
- Decision: 2026-12-29 — A menu replaces the icon row, which squeezed the tabs.
