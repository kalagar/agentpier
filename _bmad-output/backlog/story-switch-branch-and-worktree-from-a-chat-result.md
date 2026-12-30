---
title: "Switch branch and worktree from a chat"
ticket: 24
status: done
baseline_revision: "e0da616423faa5ae2f8607f1f15af6f2d51da11a"
---

## Verification & AC Proof

`swift build` and `swift run AgentPier --self-check` passed after the last edit.

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | composer/Sources/AgentPier/Workspace/FolderStatus.swift `Switcher` | Scratch app, Default theme | `repo-fix · fix` shows. Terminal theme NOT VERIFIED |
| REQ-02 | composer/Sources/AgentPier/Workspace/GitRepo.swift `branches` | self-check `checkWorktrees` | local branches only; menu NOT VERIFIED in the app |
| REQ-03 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `switchBranch` | self-check (git refusal only) | NOT VERIFIED in the app |
| REQ-04 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `switchBranch` | none | NOT VERIFIED in the app |
| REQ-05 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `switchBranch` | none | NOT VERIFIED in the app |
| REQ-06 | composer/Sources/AgentPier/Workspace/GitRepo.swift `switchBranch` | self-check | git names the branch; alert NOT VERIFIED in the app |
| REQ-07 | composer/Sources/AgentPier/Workspace/FolderStatus.swift `readGit` | none | NOT VERIFIED in the app |
| REQ-08 | composer/Sources/AgentPier/Workspace/GitRepo.swift `parse` | self-check | names, subfolder and removed worktrees pass; menu NOT VERIFIED in the app |
| REQ-09 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `move` | CLI probe: Claude and Codex write in the worktree | NOT VERIFIED in the app |
| REQ-10 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `move`/`rebuild` | CLI probe: same conversation continues in a second worktree | NOT VERIFIED in the app |
| REQ-15 | composer/Sources/AgentPier/Workspace/GitRepo.swift `unfinished` | self-check | uncommitted, unpushed, no remote pass; pushed-but-unmerged NOT VERIFIED |
| REQ-16 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `mayLeave` | self-check (texts) | alert NOT VERIFIED in the app |
| REQ-17 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `mayLeave` | none | NOT VERIFIED in the app |
| REQ-11 | composer/Sources/AgentPier/Workspace/SessionStore.swift `Session.saved` | Scratch app restart with a saved folder | new chat restored in worktree; started chat NOT VERIFIED in the app |
| REQ-12 | composer/Sources/AgentPier/Workspace/SessionStore.swift `DeferredChat` | none | NOT VERIFIED in the app |
| REQ-13 | composer/Sources/AgentPier/Workspace/PastConversations.swift `Folders` | self-check `checkPast` | worktree chat listed; removed worktree and ⌘K NOT VERIFIED in the app |
| REQ-14 | composer/Sources/AgentPier/Workspace/FolderStatus.swift `GitState.read` | unchanged behaviour | NOT VERIFIED in the app |
| REQ-18 | composer/Sources/AgentPier/Workspace/WorkspaceView.swift 3 s poll | none | NOT VERIFIED in the app |
| REQ-19 | composer/Sources/AgentPier/Workspace/FolderStatus.swift `GitState.init` | self-check `checkGitState` | short commit id |
| REQ-20 | composer/Sources/AgentPier/Workspace/PastConversations.swift `lastCwd` | self-check; Codex probe of `thread/list` | last folder used; app flow NOT VERIFIED in the app |
| REQ-21 | composer/Sources/AgentPier/Workspace/SessionStore.swift `Session.place` | none | NOT VERIFIED in the app |
| INV-3 | no settings write added | diff review | holds |
| INV-4 | composer/Sources/AgentPier/Workspace/SessionStore.swift | self-check | holds |
| INV-5 | launcher gets no switchers | `./install.sh --yes --home <tmp>` | exit 0; launcher in cmux NOT VERIFIED |
| INV-6 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift blocked-tab guard, `startChat(place)` | review | holds by reading |
| INV-7 | composer/Sources/AgentPier/Workspace/WorkspaceController.swift `rebuild` | review | no message is sent on a move |

The first check of the ticket passed: with `claude` 2.1.358 and `codex-cli` 0.180.0, each continued a conversation in another worktree.

## Rulings

- The switcher is one native menu (branches, then worktrees). No design exists. Cost if wrong: a new view.
- A move closes the tab's side panel processes and side chats, after a question. Cost if wrong: they must be carried over.
- Removed worktrees are listed only if AgentPier saw them before removal. Cost if wrong: older conversations are missing under the project.
- After a move, the Changes tab uses the agent's records, not the earlier folder's git snapshots.

## Review

Level medium, one fresh reviewer for both passes. 11 findings: 10 fixed (copilot in a worktree, main worktree missing from past lists, blocked tab, snapshots after a move, side chats, switch timeout, slow polling, removed worktree on first message, two worktrees with one name, subfolder project).

Rejected: "Codex may keep the first folder" - `thread/list` showed the resumed folder in a live probe.

## Done

2026-12-31: Mansour marked the story done after trying it. The checks marked NOT VERIFIED above have no recorded result.
