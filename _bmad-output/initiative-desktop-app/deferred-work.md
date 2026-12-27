- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: A message sent to a restored conversation is lost if the app crashes before the agent records it.
  evidence: `DeferredChat.answered` is true for every restored chat, so `unconfirmed` never holds the text. Not caused by this change.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: Closing a busy tab, reopening it and sending at once might run two agents on one conversation.
  evidence: Unverified, medium. To settle: close a busy tab, press Shift-Command-T, send within 3 seconds and list the agent processes.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: The New Chat button might appear after a network or sign-in error in Codex.
  evidence: Unverified, medium. To settle: resume a real Codex conversation offline and signed out, and see whether the error contains `thread/resume failed`.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity-retrospective.md`
  summary: Two Codex accounts side by side were never checked.
  evidence: Mansour has no second Codex account as of 2026-12-27. To settle: sign in to one, then run a command that prints `$PWD` and `$CODEX_HOME` in a tab of each account.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity-retrospective.md`
  summary: The retrospective's findings marked "Defer" are open: F12 to F15, F18 to F25, F28 and F30 to F32.
  evidence: Listed with their sources in the retrospective, section Findings.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/tickets/story-codex-cards-are-safe-to-answer-result.md`
  summary: A command can go on after its subagent was interrupted by the agent that started it, and AgentPier then shows no Stop and does not ask before closing.
  evidence: Recorded with codex-cli 0.180.0: the subagent's turn ends as `interrupted` while its shell command keeps running. Closing the tab ends it.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/tickets/story-codex-cards-are-safe-to-answer-result.md`
  summary: Closing a Claude tab might lose an open card without naming it, if Claude ever asks while idle.
  evidence: Unverified. `Session.openCard` covers Codex only. To settle: let a background agent in Claude ask for approval after the main turn has ended.
