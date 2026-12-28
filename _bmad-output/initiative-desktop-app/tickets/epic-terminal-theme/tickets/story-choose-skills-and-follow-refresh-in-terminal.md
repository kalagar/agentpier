---
id: 6
type: "story"
title: "Choose skills and follow refresh in Terminal"
parent: epic-terminal-theme
covers: ["E10-REQ-22","E10-REQ-23","E10-REQ-24"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/Suggestions.swift","composer/Sources/AgentPier/Workspace/SelfCheck/SelfCheckSkills.swift","composer/Sources/AgentPier/Workspace/ChatView.swift","composer/Sources/AgentPier/Composer/ComposerView.swift"]
after: [5]
hitl: false
risk: "medium"
refined: true
---

# Choose skills and follow refresh in Terminal

## Description

Find the right skill for the current folder and tell when the list is still loading or out of date.

[Skills List](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-7490) · [Skills List Refreshing](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-7728)

## Requirements

- **E10-REQ-22 (OKR-1):** In Terminal the current suggestions menu shall show the skill name, available description and source when known. Distinguish duplicate names, highlight the keyboard selection and keep the typed filter visible.
- **E10-REQ-23:** When discovery is running, empty or failed, the menu shall distinguish these states using accessible text. Show stale results as outdated only for the same account and project. Expose existing retry actions when supported.
- **E10-REQ-24 (OKR-2):** When a user selects a skill, the composer shall keep the existing provider syntax and selection behavior. A refresh or theme switch shall never send the draft or replace the selection with a different skill.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use Theme and the existing native views. Keep Default, control positions and behavior unchanged. Use existing suggestion data. Story 9.4 owns provider refresh and validation. Do not add a separate skills window, file opener or new shortcuts.

## Verification

- Use Claude commands and two Codex skills with the same name but different paths. Filter, move by keyboard, select and dismiss. Check the draft, focus and VoiceOver labels.
- Delay a refresh, switch projects, then return an old result. Test an empty list, failure and retry. Check ordinary typing still works, no other project results appear and no message is sent.
- Run the app self-check. Compare both themes with the listed frames. Record interruptions to daily use (OKR-1) and lost tabs or conversations (OKR-2, target zero).
