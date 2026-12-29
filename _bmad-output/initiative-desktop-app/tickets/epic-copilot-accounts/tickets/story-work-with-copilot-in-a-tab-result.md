---
title: "Work with Copilot in a tab"
ticket: 2
status: built
interactive: true
review: "medium"
baseline_revision: "268848db7a05a8cdaede23d8fda428a869aae4b4"
---

# Work with Copilot in a tab: result

Built: sign-in, sign-out and their state, live model and effort lists, the levels Manual, Assisted and Allow All, and earlier messages on reopen.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier/`. "SC" is `swift run AgentPier --self-check`, passed. "Live" is a direct ACP probe of Copilot CLI 1.0.129, not the app window.

| ID | Implementation | Executed test | Observed result |
|---|---|---|---|
| E06-REQ-01 | `Composer/ComposerModel.swift:207` | SC (providers) | Copilot is in a tab's account list, after the others. Menu by hand: NOT VERIFIED |
| E06-REQ-03 | `SessionLauncher/SessionLauncher.swift:86`, `Workspace/WorkspaceController.swift:635` | Build | Sign-in, sign-out and a closed window: NOT VERIFIED |
| E06-REQ-04 | `Workspace/AuthStatus.swift:41` | SC: not found, sign-in required, other error, timeout. Live: signed in and empty home | Only "not found" reads as signed in. Signed out with `gh` signed in: NOT VERIFIED |
| E06-REQ-06 | `Composer/ComposerModel.swift:181` | Unchanged | NOT VERIFIED |
| E06-REQ-07 | `Workspace/CopilotChat.swift:229` | SC | Copilot's words show and the message returns |
| E06-REQ-08 | `Workspace/CopilotChat.swift:281` | SC (stub), tool output in both of Copilot's shapes. Live: replayed shape | Text arrives; tool output and refusal reasons are read. Live in the app: NOT VERIFIED |
| E06-REQ-09 | `Providers/CopilotProvider.swift:21`, `Workspace/CopilotChat.swift:126` | SC. Live: 26 models, effort per model | Model and effort are set before the message. A gone model sends nothing |
| E06-REQ-10 | `Workspace/CopilotChat.swift:83` | SC: stop before connect | Stop during `sleep 60`: NOT VERIFIED |
| E06-REQ-11 | `Workspace/CopilotChat.swift:281` | SC. Live: Manual | Copilot asked before `touch` |
| E06-REQ-12 | `Workspace/CopilotChat.swift` `answer` | SC. Live: rejected | The rejected command did not run. Allow in the app: NOT VERIFIED |
| E06-REQ-13 | `Workspace/CopilotChat.swift:289` | Unchanged, no self-check case | NOT VERIFIED |
| E06-REQ-14 | `Workspace/CopilotChat.swift:212` | Unchanged | NOT VERIFIED |
| E06-REQ-15 | `Workspace/SessionHistory.swift:39` | SC. Live: replay shape of `session/load` | Messages and tool cards are read without a prompt. Quit and reopen: NOT VERIFIED |
| E06-REQ-16 | `Agents/Agent.swift:57` | SC, `./install.sh --yes --home "$(mktemp -d)"` | No Copilot entry in the installed files |
| E06-REQ-20 | `Providers/PermissionMode.swift`, `Workspace/CopilotChat.swift:107` | SC: change mid-turn. Live: Manual and Allow All | Manual asked; Allow All did not. Assisted and the menu: NOT VERIFIED |
| INV-1 | No prompt is added to preferences | Code reading | Holds |
| INV-2 | `Providers/CopilotProvider.swift:6` | SC: token variables removed | No sign-in file or Keychain item is read |
| INV-3 | Choices go over ACP per session | Live: the next process had the old model and level | Comparing `~/.copilot` before and after: NOT VERIFIED |
| INV-4 | Restore as above | SC | Quit while Copilot works: NOT VERIFIED |
| INV-5 | Installer and cmux files unchanged | Installer check | Holds |
| INV-6 | Tab folder and cleaned environment | SC | Account and folder in a live tab: NOT VERIFIED |
| INV-7 | Reopen uses only `session/load` | SC: a prompt-free replay | Holds in the self-check. Wait in the app: NOT VERIFIED |

Also run: `swift build`, `./composer/scripts/build.sh --no-install`.

## Decisions

- Ruling: the sign-in check loads a conversation that does not exist. A new session per check would leave folders in Copilot's history. Cost if wrong: a later CLI answers differently and the state reads "Could not check".
- Ruling: the ticket's Accounts line was the footer in Figma frame 1-2605, which the app did not have. It was added. Cost if wrong: one extra line.
- Ruling: built in the worktree `../agentpier-story-6.2`, because another session was editing and committing in the main tree.

## Review

Level medium, one fresh reviewer. Three findings, all confirmed and fixed: a stale effort under Default, a half-read model list saved as complete, and "Live from Codex" in the Copilot menu. No findings rejected. Open points for a check by hand: a level that Copilot refuses, a folder-trust prompt in the sign-out window, and empty conversations from model discovery.
