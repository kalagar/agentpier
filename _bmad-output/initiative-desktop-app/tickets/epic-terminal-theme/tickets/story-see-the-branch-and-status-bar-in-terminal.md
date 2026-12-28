---
id: 7
type: "story"
title: "See the git branch, and the status bar in Terminal"
parent: epic-terminal-theme
covers: ["E10-REQ-25","E10-REQ-26"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift","composer/Sources/AgentPier/Workspace/ChatView.swift","composer/Sources/AgentPier/Composer/ComposerView.swift","composer/Sources/AgentPier/Providers/Usage.swift","composer/Sources/AgentPier/Workspace/ClaudeChat.swift","composer/Sources/AgentPier/Workspace/CodexChat.swift"]
after: [6]
hitl: false
risk: "medium"
refined: true
---

# See the git branch, and the status bar in Terminal

## Description

See the branch, context use and limit of the current chat.

[Terminal Workspace v2, status bar and branch](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=88-4806)
[Default new chat, branch below the composer](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=55-2065)

## Requirements

- **E10-REQ-25 (OKR-1):** In both themes the app shall show the git branch of the chat's folder and its count of changed files, on the new chat screen and in a chat. Terminal shows them in the composer path; Default shows them as a quiet label below the composer. Where there is no repository or git cannot answer, leave them out. Reading shall not change the repository.
- **E10-REQ-26 (OKR-1):** In Terminal a status bar shall show the project, branch, context use, 5-hour limit and time, as in Figma. It shall follow the selected chat's account and folder. Leave out a value the app does not know; never make one up.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use Theme and the existing native views. In Default the only change is the branch label. The status bar is Terminal only and is the one new row. It only shows values: no branch switching and no worktrees.

Figma gives Default a branch on the new chat screen only, with no changed count, and nothing in a chat. Use the same label in both places. The Worktree switch in that frame is not part of this.

Assumption: the branch and count are read again when a chat is selected, a turn ends and the app comes to the front.

Unknown: what Claude and Codex each report for context use. Check this first; where a provider reports nothing, leave the value out.

## Verification

- Check a repository with changes, a clean one, a detached HEAD and a folder without git. Switch between chats of different projects and accounts: no value may carry over. Check unavailable context use and limit, VoiceOver labels and a narrow zoomed window. Check the branch and count in both themes. Default shows no status bar.
- Run the app self-check. Compare with the listed frames. Record interruptions to daily use (OKR-1) and lost tabs or conversations (OKR-2, target zero).
