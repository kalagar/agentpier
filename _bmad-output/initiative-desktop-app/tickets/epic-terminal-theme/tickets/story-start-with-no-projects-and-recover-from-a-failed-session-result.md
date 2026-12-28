---
title: "Start with no projects and recover from a failed session"
ticket: 5
status: built
interactive: true
review: "medium"
baseline_revision: "00978b8"
---

# Result

Terminal shows the Figma empty state for no projects, and a failure block when an agent did not start. The block offers sign in, and new chat where the chat has ended. Default is unchanged.

## Verification & AC Proof

`B` = `cd composer && swift build` (passed). `S` = `swift run AgentPier --self-check` (passed). `R` = offscreen renders from a temporary copy of the views.

| ID | Implementation | Command | Observed |
|----|----------------|---------|----------|
| E10-REQ-19 | `NoProjectsPrompt`, `terminalNoProjects` (WorkspaceView.swift), `EmptyState` (Zoom.swift) | B, R | Prompt and button match the frame. Sidebar row, ⌘O and inspector in the live window NOT VERIFIED. |
| E10-REQ-20 | `StartFailureView` (ChatView.swift), `failedStart` (ClaudeChat, CodexChat, ComposerModel) | B, S, R | Never answered and never opened: failure block. Answered or opened: "Session ended". "Not sent" only when the message returned. Codex case has no self-check. |
| E10-REQ-21 | State stays in the models; views only restyle | B | Theme switch with a draft and attachments NOT VERIFIED live. No code path retries, sends or signs in without a click. |
| INV-1 to INV-7 | No new preference, credential or agent-setting write | diff read | No change to those paths. |
| OKR-1 | | | Interruptions to daily use: NOT MEASURED (not installed). |
| OKR-2 | | S | Lost tabs or conversations: none seen in the self-check. Live use NOT MEASURED. |
| Verification: scratch home, keyboard, VoiceOver, focus, both frames | | | NOT VERIFIED (the shell cannot drive or capture the app). |

## Differences from Figma

- No "restart session" or "copy details": the story excludes a restart command and log export.
- No "or drop a folder onto the window": the workspace takes no folder drop.
- No command and exit-code box: the app does not keep them apart from the reason.
- Sign in has no ⏎ hint, because Return belongs to the message field.
- A new chat that fails returns to the new-chat screen with the draft, as before. The block sits below the composer there.
- The status bar belongs to story 10.7.
- "Saved and was not sent" reads "still here and was not sent": the draft file can fail to save.

## Review

- Level: medium, one independent reviewer. One finding, fixed: a session that had opened or accepted the message could be labelled "Could not start".
- Not settled: if a signed-out Claude replies with a normal assistant message, the block does not show. A signed-out account settles it.
- The reviewer did not see the fix. The self-check passed after it.
