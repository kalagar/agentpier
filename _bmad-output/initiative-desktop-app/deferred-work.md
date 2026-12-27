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
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume-retrospective.md`
  summary: The epic History and resume was closed with four checks open.
  evidence: Not verified as of 2026-12-27. To settle: continue a real Claude and a real Codex conversation started in a terminal; close one of these tabs, restart, reopen it and send a message; type in a chat and switch tabs while the lists load; start a session from the launcher in cmux.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume-retrospective.md`
  summary: A Codex older than 0.180.0 may reject the sort order, and arrow keys under "Continue in" with several new tabs are not settled.
  evidence: Open points in the result of "Past conversations in each project", section Review.
