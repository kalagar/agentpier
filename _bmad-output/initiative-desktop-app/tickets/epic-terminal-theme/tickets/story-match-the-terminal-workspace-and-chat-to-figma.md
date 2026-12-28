---
id: 4
type: "story"
title: "Match the Terminal workspace and chat to Figma"
parent: epic-terminal-theme
covers: ["E10-REQ-14","E10-REQ-15","E10-REQ-16","E10-REQ-17","E10-REQ-18"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift","composer/Sources/AgentPier/Workspace/SettingsView.swift","composer/Sources/AgentPier/Workspace/ChatView.swift","composer/Sources/AgentPier/Workspace/SearchPalette.swift","composer/Sources/AgentPier/Composer/ComposerView.swift","composer/Sources/AgentPier/Pickers/ModelPicker.swift","composer/Sources/AgentPier/Pickers/EffortPicker.swift"]
after: [3]
hitl: false
risk: "medium"
refined: true
---

# Match the Terminal workspace and chat to Figma

## Description

Use the Figma details when choosing an account, starting a chat and reviewing a reply.

[Terminal Workspace v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-4806) · [New Chat v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-5157) · [Command Palette v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-5328) · [Model & Effort Picker v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-5515) · [Settings (Accounts) v2](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-6187)

## Requirements

- **E10-REQ-14 (OKR-1):** In Terminal the project tree shall show branches for earlier chats, a clear selected row and distinct status marks for working, finished and needs you. Keep tab numbers and status names available to VoiceOver.
- **E10-REQ-15:** Settings shall show account names, sign-in state, color, usage and reset times with the compact labels and thin rules shown in Figma. Keep the existing theme picker and handle missing usage without made-up values.
- **E10-REQ-16:** New and active chats shall use the Figma prompt mark, compact control labels and square borders for existing actions. Keep the current send shortcut and button positions.
- **E10-REQ-17:** Tool rows, code edits and approvals shall show a clear action, result and focus using text as well as color. Keep code selectable and long answers readable.
- **E10-REQ-18 (OKR-2):** Search, model and effort menus shall show their existing groups, active choice and keyboard focus clearly. Keep separate pickers and existing keyboard actions.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use Theme and the existing native views. Keep Default, control positions and behavior unchanged. Check the result of 10.1 and 10.2 first. Change only gaps. The right panel belongs to 10.3.

## Verification

- Compare the five frames in a scratch app using Claude and Codex. Check account colors, unavailable usage, a long title, a nested history row and each tab state.
- At increased zoom in a narrow window, select a model, cancel effort, search with arrows and Escape, copy code and reach approval actions by keyboard. Check labels with VoiceOver. Switch back during a reply and check one stream, same scroll position, attachments and draft.
- Run the app self-check. Compare both themes with the listed frames. Record interruptions to daily use (OKR-1) and lost tabs or conversations (OKR-2, target zero).
