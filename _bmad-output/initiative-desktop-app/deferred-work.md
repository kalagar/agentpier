- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: A message sent to a restored conversation is lost if the app crashes before the agent records it.
  evidence: `DeferredChat.answered` is true for every restored chat, so `unconfirmed` never holds the text. Not caused by this change.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: Closing a busy tab, reopening it and sending at once might run two agents on one conversation.
  evidence: Unverified, medium. To settle: close a busy tab, press Shift-Command-T, send within 3 seconds and list the agent processes.
- source_plan: `_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue-result.md`
  summary: The New Chat button might appear after a network or sign-in error in Codex.
  evidence: Unverified, medium. To settle: resume a real Codex conversation offline and signed out, and see whether the error contains `thread/resume failed`.
