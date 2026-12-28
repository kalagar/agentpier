---
id: 3
type: story
title: "Keep side panel work running in Terminal"
parent: epic-terminal-theme
covers: ["E10-REQ-11","E10-REQ-12","E10-REQ-13"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/SidePanel.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift","_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [2]
refined: true
hitl: false
risk: medium
---

# Keep side panel work running in Terminal

## Description

Use the current right panel beside a live chat while changing themes. Use [Codex & Terminal](https://stitch.google.com/projects/13054764483836434486) for style only.

## Requirements

- **E10-REQ-11 (OKR-1) — Daily work:** In Terminal the right panel shall use the shared style for its tabs, separators, focus and status. Keep native controls and existing content renderers.
- **E10-REQ-12:** When switching themes the panel shall keep its width, visibility, active tab and running shell. No process may restart or receive input from the switch.
- **E10-REQ-13 (OKR-2) — Keep work:** After switching back to Default the app shall keep its existing close and resume behavior without sending a prompt or running a command on resume.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use the same native views and layout in both themes. Only style existing features.

## Verification

- Run a clock in a side terminal beside Codex. Record the shell PID, resize, toggle twice and check continuous output, same PID, focus, selection and width. Repeat with a hidden panel.
- Open available Changes and browser tabs. Check keyboard navigation, diff selection and page state across switches. Force quit the scratch app and check restored chat tabs and idle resume. Do not expect processes to survive quit.
- Run the app self-check and compare both themes in the scratch app. Record any break in daily work (OKR-1) and count lost tabs or conversations (OKR-2, target zero).
