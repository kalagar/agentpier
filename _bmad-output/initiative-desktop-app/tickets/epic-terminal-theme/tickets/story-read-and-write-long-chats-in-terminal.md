---
id: 2
type: story
title: "Read and write long chats in Terminal"
parent: epic-terminal-theme
covers: ["E10-REQ-07","E10-REQ-08","E10-REQ-09","E10-REQ-10"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/ChatView.swift","composer/Sources/AgentPier/Workspace/SearchPalette.swift","composer/Sources/AgentPier/Composer/ComposerView.swift","composer/Sources/AgentPier/Pickers/ModelPicker.swift","composer/Sources/AgentPier/Pickers/EffortPicker.swift"]
after: [1]
refined: true
hitl: false
risk: medium
---

# Read and write long chats in Terminal

## Description

Use the same composer, search and pickers in Terminal. Read long answers without losing your place. Use [New Chat, Command Palette and Model & Effort Picker](https://stitch.google.com/projects/13054764483836434486) for style only.

## Requirements

- **E10-REQ-07 (OKR-1) — Daily work:** In new and active chats the center chat and composer shall keep their positions and actions. Apply Terminal styling to existing controls, search and model and effort choices.
- **E10-REQ-08:** At normal and increased zoom the transcript shall keep readable line spacing, wrapped prose, selectable code and reachable approval buttons. Keep existing code scrolling.
- **E10-REQ-09:** With keyboard or VoiceOver the user shall be able to find focus, read selection and status without color, choose an option and dismiss each existing picker as before.
- **E10-REQ-10 (OKR-2) — Keep work:** When the theme changes during a reply the chat shall keep streaming once, preserve the visible message and draft attachments and send nothing extra.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use the same native views and layout in both themes. Only style existing features.

## Verification

- In Claude and Codex start a new chat. Use keyboard search, cancel, then change available model and effort choices. Compare focus, labels, selected values and shortcuts in both themes.
- Scroll up during a long reply with code and a pending draft. Switch twice at increased zoom in a narrow window. Check the same message, draft, attachments and one stream. Copy code and check approval actions.
- Run the app self-check and compare both themes in the scratch app. Record any break in daily work (OKR-1) and count lost tabs or conversations (OKR-2, target zero).
