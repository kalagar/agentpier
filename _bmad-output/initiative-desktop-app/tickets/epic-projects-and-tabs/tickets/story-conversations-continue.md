---
id: 3
type: story
title: "Conversations continue"
parent: epic-projects-and-tabs
covers: ["E01-REQ-10", "E01-REQ-12", "E01-REQ-30"]
okrs: ["OKR-2"]
invariants: ["INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
after: [2]
refined: false
hitl: false
risk: high
---

# Conversations continue

## Description

A restored chat already shows its earlier messages and carries on when Mansour sends a message. This story covers what happens after a crash, and when a conversation cannot go on.

- **Stopped work:** if the app closed while the agent worked, by a crash or a confirmed quit, the tab says "Stopped" until the next message is sent. An agent waiting for an answer counts as working.
- **Leftovers:** a normal quit already stops every agent. After a crash, an agent can keep running and changing files. AgentPier ends it when it opens again, before any message can be sent.
- **Only its own:** AgentPier ends a process only if it recorded starting it, the process is still that same one, and the AgentPier that started it is gone. In doubt, it leaves the process alone.
- **When it cannot end one:** that conversation does not resume, and its tab says why.
- **When a resume fails:** the tab shows the agent's reason and offers a new chat with the same project, account, model and effort. Today the message just sent leaves the input and is lost there; it must come back as unsent text.
- **New chat:** opens in a new tab with the unsent text in its input. Nothing is sent. The old tab stays readable.
- **No new chat offered:** when the folder or account is missing, because a new chat would fail too. Those tabs keep today's message.

## Requirements

- **E01-REQ-10 — Stopped notice:** IF the app closed while an agent was working, THEN AgentPier shall mark that tab as stopped.
- **E01-REQ-12 — Resume fails:** IF a conversation cannot be resumed, THEN AgentPier shall show the reason in its tab.
- **E01-REQ-30 — Leftover agent:** IF an agent from the last run is still running, THEN AgentPier shall end it before resuming its conversation.

## Invariants & Boundaries

- Binding invariants: `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: The conversation files of Claude and Codex are only read, never written by AgentPier.
- Must not change: No prompt text is saved with the record of started processes.
- Must not change: Earlier messages show in a restored tab, a message continues the same conversation, and a normal quit stops every agent (E01-REQ-09, E01-REQ-11, E01-REQ-29, already built).

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-10 | Force-quit while an agent works, then reopen; do it for Claude and for Codex | The tab is marked as stopped | By hand in the app |
| E01-REQ-10 | Quit normally while an agent works and confirm, then reopen | The tab is marked as stopped | By hand in the app |
| E01-REQ-10 | Force-quit while one tab works and another is idle, then reopen | Only the first is marked as stopped | By hand in the app |
| E01-REQ-10 | Send a message in the stopped tab and let it finish; quit and reopen | The mark is gone | By hand in the app |
| E01-REQ-12 | Move the conversation file away, reopen, choose the new chat | The old tab shows the reason; the new tab has the same project, account, model and effort, with the unsent text, and nothing was sent | By hand in the app |
| E01-REQ-12 | Reopen, then move the conversation file away, then send a message; do it for Claude and for Codex | The tab shows the agent's reason and offers a new chat; the message is back as unsent text | By hand in the app |
| E01-REQ-12 | Remove the account, or move the project folder, then reopen | The tab names what is missing and offers no new chat | By hand in the app |
| E01-REQ-30 | Force-quit while an agent runs a long command, reopen, list processes before pressing Return; do it for Claude and for Codex | The old agent process is gone | By hand in the app |
| E01-REQ-30 | Then press Return in its tab | Exactly one agent process works on the conversation | By hand in the app |
| E01-REQ-30 | Force-quit after sending a first message but before the answer, then reopen | The old agent process is gone and the message is back as unsent text | By hand in the app |
| E01-REQ-30, not ours | The same as the first case, with `claude` also running in a terminal outside AgentPier | The outside process keeps running | By hand in the app |
| E01-REQ-30, reused number | Give the saved record the process number of an unrelated process with another start time, then open | The unrelated process keeps running | Self-check |
| E01-REQ-30, second copy | Open a test build that shares the saved state while the installed app has a working agent | That agent keeps running | By hand in the app |
| E01-REQ-30, cannot end | Simulate a leftover agent that does not end | The conversation does not resume, its tab says why, and the text stays | Self-check |
| Already built | Reopen a Claude tab, a Codex tab and one closed tab with ⇧⌘T; in each, ask for a word given before | Earlier messages show, and the agent answers with that word | By hand in the app |
| Already built | Quit normally while an agent works, then list processes | The agent process is gone | By hand in the app |
| INV-4 | Force-quit while an agent works, then reopen | The same tabs return | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-6 | Compare the account and folder in the tab with the running process | They match | By hand |
| INV-7 | Look at the conversation before pressing Return | No message was sent and no turn started | By hand |

Verify: Tell an agent a word, force-quit while it works, reopen, ask for the word, and get the right answer in the same tab, for both Claude and Codex.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes

## Notes

- Decision: 2026-12-26 — Cut down to what `main` lacks at 169be51. Reading, continuing and stopping on quit are built; see `composer/Sources/AgentPier/Workspace/SessionHistory.swift` and `SessionStore.swift` (`DeferredChat`). Found by reading the code, not by running it.
- Decision: 2026-12-26 — Earlier Codex messages come from `codex app-server` (`thread/read`), as `main` already does.
- Decision: 2026-12-26 — Risk stays high, because this story ends processes left by an earlier run.
- Decision: 2026-12-26 — Extra check for the high risk: after a force-quit during a file edit, reopen and confirm that only one agent works on the conversation.
- Decision: 2026-12-26 — "Before resuming" means when AgentPier opens. Otherwise a tab could say "Stopped" while its agent still changes files. Confirmed by Mansour, like the next three.
- Decision: 2026-12-26 — The new chat opens in a new tab, and the failed tab stays readable.
- Decision: 2026-12-26 — A confirmed normal quit marks the tab as stopped too, as the PRD's rule for "Stopped" says.
- Decision: 2026-12-26 — A first message that was never answered comes back as unsent text in an unstarted tab, without the stopped mark.
- Risk to check early: how `codex exec resume` reacts to a conversation that is gone. If it starts a new one without an error, AgentPier must notice this itself.
