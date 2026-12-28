---
id: 3
type: story
title: "Keep side panel work running in Terminal"
parent: epic-terminal-theme
covers: ["E10-REQ-11","E10-REQ-12","E10-REQ-13"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/SidePanel.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift","_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md","composer/Sources/AgentPier/Workspace/ChangesView.swift","composer/Sources/AgentPier/Workspace/TerminalHost.swift","composer/Sources/AgentPier/Workspace/BrowserView.swift","composer/Sources/AgentPier/Workspace/SideChatView.swift","composer/Sources/AgentPier/Workspace/McpView.swift"]
after: [2]
refined: true
hitl: false
risk: medium
---

# Keep side panel work running in Terminal

## Description

Use the existing panel. Match the app controls in these Figma views. Keep the current panel behavior.

[Terminal Workspace v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-4806) · [Codex & Terminal v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-5905) · [Inspector MCP](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-6469) · [Inspector Browser](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-6814) · [Inspector Side Chat](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-7193)

## Requirements

- **E10-REQ-11 (OKR-1) — Daily work:** In Terminal the right panel shall use the shared style for its tabs, separators, focus and status. Keep native controls and existing content renderers.
- **E10-REQ-12:** When switching themes the panel shall keep its width, visibility, active tab and running shell. No process may restart or receive input from the switch.
- **E10-REQ-13 (OKR-2) — Keep work:** After switching back to Default the app shall keep its existing close and resume behavior without sending a prompt or running a command on resume.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use the same native views and layout in both themes. Only style existing features.

## Verification

- Switch with a side question pending. Check the draft, answer and parent chat stay separate. Check MCP loading, connected and failed rows with keyboard and VoiceOver. Switching must not reconnect, sign in, reload a page or repeat a question.

- Run a clock in a side terminal beside Codex. Record the shell PID, resize, toggle twice and check continuous output, same PID, focus, selection and width. Repeat with a hidden panel.
- Open available Changes and browser tabs. Check keyboard navigation, diff selection and page state across switches. Force quit the scratch app and check restored chat tabs and idle resume. Do not expect processes to survive quit.
- Run the app self-check and compare both themes in the scratch app. Record any break in daily work (OKR-1) and count lost tabs or conversations (OKR-2, target zero).
