---
id: 5
type: "story"
title: "Start with no projects and recover from a failed session"
parent: epic-terminal-theme
covers: ["E10-REQ-19","E10-REQ-20","E10-REQ-21"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift","composer/Sources/AgentPier/Workspace/SessionStore.swift","composer/Sources/AgentPier/Workspace/ChatView.swift","composer/Sources/AgentPier/Composer/ComposerView.swift","composer/Sources/AgentPier/Workspace/ChangesView.swift"]
after: [4]
hitl: false
risk: "medium"
refined: true
---

# Start with no projects and recover from a failed session

## Description

Understand how to add the first project and what happened when an agent failed to start.

[No Projects](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-7988) · [Session Failed](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-8079)

## Requirements

- **E10-REQ-19 (OKR-1):** When no project is open, Terminal shall show a clear empty state and the existing Add Project action with ⌘O. An open inspector shall show its existing empty state without data from the last project.
- **E10-REQ-20:** If a session fails to start, Terminal shall show the account, available reason and existing recovery actions. Distinguish a failed start from a session that already ran. Only say a message was not sent when the app knows this.
- **E10-REQ-21 (OKR-2):** On a failed start the app shall preserve the unsent draft and attachments across a theme change. Never retry, sign in or send on a theme change. Keep ended sessions disabled and show the empty Changes state when applicable.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use Theme and the existing native views. Keep Default, control positions and behavior unchanged. No new drag target, authentication flow, restart command or log export.

## Verification

- Use a fresh scratch home. Cancel Add Project, then add a folder by keyboard. Switch themes in each state and check the sidebar and inspector.
- Use a failing stub before acceptance, then one that stops after acceptance. Compare the messages. Check focus, draft and attachments after switching twice and count zero automatic retries. Check Default is unchanged.
- Run the app self-check. Compare both themes with the listed frames. Record interruptions to daily use (OKR-1) and lost tabs or conversations (OKR-2, target zero).
