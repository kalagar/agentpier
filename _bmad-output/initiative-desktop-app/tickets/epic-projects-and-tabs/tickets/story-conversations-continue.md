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

- **Stopped work:** if the app closed while the agent worked, the tab says it was stopped. Today only an unfinished tool step says so.
- **Leftovers:** a normal quit already stops every agent. After a crash, an agent that is still running is ended before its conversation resumes, so two never work on one conversation. Only a process that AgentPier started may be ended.
- **When it fails:** today the tab gives a reason if the conversation or the folder is missing. It must also give one when the agent refuses to resume, and offer a new chat. Unsent text stays.

## Requirements

- **E01-REQ-10 — Stopped notice:** IF the app closed while an agent was working, THEN AgentPier shall mark that tab as stopped.
- **E01-REQ-12 — Resume fails:** IF a conversation cannot be resumed, THEN AgentPier shall show the reason in its tab.
- **E01-REQ-30 — Leftover agent:** IF an agent from the last run is still running, THEN AgentPier shall end it before resuming its conversation.

## Invariants & Boundaries

- Binding invariants: `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: The conversation files of Claude and Codex are only read, never written by AgentPier.
- Must not change: Earlier messages show in a restored tab, a message continues the same conversation, and a normal quit stops every agent (E01-REQ-09, E01-REQ-11, E01-REQ-29, already built).

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-10 | Force-quit while an agent works, then reopen | The tab is marked as stopped | By hand in the app |
| E01-REQ-12 | Move the conversation file away, then send a message | The tab shows the reason and offers a new chat; the text stays | By hand in the app |
| E01-REQ-30 | Force-quit while an agent works, reopen, press Return in its tab | The old process has ended and only one works on the conversation | By hand in the app |
| E01-REQ-30 | The same, with `claude` also running in a terminal outside AgentPier | The outside process keeps running | By hand in the app |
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
