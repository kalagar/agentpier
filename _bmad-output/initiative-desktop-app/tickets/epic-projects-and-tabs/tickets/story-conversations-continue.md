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
refined: true
hitl: false
risk: high
---

# Conversations continue

## Description

A restored chat already shows its earlier messages and carries on when Mansour sends a message. This story covers what happens after a crash, and when a conversation cannot go on.

- **Stopped work:** if the app closed while the agent worked, by a crash or a confirmed quit, the tab says "Stopped" until the next message is sent. An agent waiting for an answer counts as working. A first message that was never answered is the exception: it comes back as unsent text, without the mark.
- **How it looks:** as drawn in Figma. The project in the sidebar shows "Stopped" too. The chat ends with a line such as "AgentPier closed while Claude was working, 14:32", naming the agent, and below it the note "This conversation is ready to continue. Nothing runs until you send a message." The time is the last one AgentPier recorded before it closed. The sidebar mark and the note go away with the next message.
- **Leftovers:** a normal quit already stops every agent. After a crash, an agent can keep running and changing files. AgentPier ends it, and any command it was running, when it opens again, before any message can be sent.
- **Only its own:** AgentPier ends a process only if it recorded starting it, the process is still that same one, and the AgentPier that started it is gone. In doubt, it leaves the process alone.
- **When it cannot end one:** that conversation does not resume, and its tab says why. It offers no new chat, because that would work in the same folder as the agent still running.
- **When a resume fails:** if the conversation is gone or the agent says it cannot be resumed, the tab shows the agent's reason and offers a new chat with the same project, account, model and effort. Today the message just sent leaves the input and is lost there; it must come back as unsent text.
- **New chat:** offered with Figma's existing notice and button. It opens in a new tab with the unsent text in its input. Nothing is sent. The old tab stays readable.
- **No new chat offered:** when the folder or account is missing, because a new chat would fail too. The same goes for a network error, a usage limit or a sign-out, because the conversation still exists. Those tabs keep today's behaviour.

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
| E01-REQ-10, look | The same as above, compared with Figma's restored session | The project shows "Stopped" in the sidebar; the chat ends with the line naming the agent and the time, then the note | By hand in the app |
| E01-REQ-10 | Then send nothing, quit and reopen | The tab is still marked as stopped | By hand in the app |
| E01-REQ-10 | Force-quit while Claude waits for an answer to a question, then reopen | The tab is marked as stopped | By hand in the app |
| E01-REQ-10 | Quit normally while an agent works and confirm, then reopen | The tab is marked as stopped | By hand in the app |
| E01-REQ-10 | Force-quit while one tab works and another is idle, then reopen | Only the first is marked as stopped | By hand in the app |
| E01-REQ-10 | Send a message in the stopped tab and let it finish; quit and reopen | The mark in the tab and the sidebar and the note are gone | By hand in the app |
| E01-REQ-12 | Type text without sending it, quit, move the conversation file away, reopen, choose the new chat | The old tab shows the reason; the new tab has the same project, account, model and effort, with the unsent text, and nothing was sent | By hand in the app |
| E01-REQ-12 | Reopen, then move the conversation file away, then send a message; do it for Claude and for Codex | The tab shows the agent's reason and offers a new chat; the message is back as unsent text | By hand in the app |
| E01-REQ-12 | Remove the account, or move the project folder, then reopen | The tab names what is missing and offers no new chat | By hand in the app |
| E01-REQ-12, other error | Reopen, turn the network off, send a message | The tab shows the error and offers no new chat | By hand in the app |
| E01-REQ-30 | Force-quit while an agent runs a long command, list processes, reopen, list them again before sending anything; do it for Claude and for Codex | The old agent process and its command are gone | By hand in the app |
| E01-REQ-30 | Then send a message in its tab | Exactly one agent process works on the conversation | By hand in the app |
| E01-REQ-30 | Force-quit after sending a first message but before the answer, list processes, then reopen | The old agent process is gone and the message is back as unsent text | By hand in the app |
| E01-REQ-30, not ours | The same as the first case, with `claude` also running in a terminal outside AgentPier | The outside process keeps running | By hand in the app |
| E01-REQ-30, reused number | Give the saved record the process number of an unrelated process with another start time, then open | The unrelated process keeps running | Self-check |
| E01-REQ-30, second copy | Run two copies of the new build with different app IDs and the same test home folder; open the second while the first has a working agent | That agent keeps running | By hand in the app |
| E01-REQ-30, cannot end | Simulate a leftover agent that does not end | The conversation does not resume, its tab says why and offers no new chat, and the text stays | Self-check |
| Already built | Reopen a Claude tab, a Codex tab and one closed tab with ⇧⌘T; in each, ask for a word given before | Earlier messages show, and the agent answers with that word | By hand in the app |
| Already built | Quit normally while an agent works, then list processes | The agent process is gone | By hand in the app |
| INV-4 | Force-quit while an agent works, then reopen | The same tabs return | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-6 | Compare the account and folder in the tab with the running process | They match | By hand |
| INV-7 | Look at the conversation before pressing Return | No message was sent and no turn started | By hand |

The leftover cases count only if the old agent still runs after the force-quit and before reopening. If it ends by itself, that run proves nothing.

Verify: Tell an agent a word, force-quit while it works, reopen, ask for the word, and get the right answer in the same tab, for both Claude and Codex.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2364 (06 Restored Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-338 (Notice)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=8-366 (Button)

## Notes

- Decision: 2026-12-26 — Cut down to what `main` lacks at 169be51. Reading, continuing and stopping on quit are built; see `composer/Sources/AgentPier/Workspace/SessionHistory.swift` and `SessionStore.swift` (`DeferredChat`). Found by reading the code, not by running it.
- Decision: 2026-12-26 — Earlier Codex messages come from `codex app-server` (`thread/read`), as `main` already does.
- Decision: 2026-12-26 — Risk stays high, because this story ends processes left by an earlier run.
- Decision: 2026-12-26 — Extra check for the high risk: after a force-quit during a file edit, reopen and confirm that only one agent works on the conversation.
- Decision: 2026-12-26 — "Before resuming" means when AgentPier opens. Otherwise a tab could say "Stopped" while its agent still changes files. Confirmed by Mansour, like the next three.
- Decision: 2026-12-26 — The new chat opens in a new tab, and the failed tab stays readable.
- Decision: 2026-12-26 — A confirmed normal quit marks the tab as stopped too, as the PRD's rule for "Stopped" says.
- Decision: 2026-12-26 — A first message that was never answered comes back as unsent text in an unstarted tab, without the stopped mark.
- Decision: 2026-12-26 — Ending a leftover agent also ends the command it was running. Confirmed by Mansour, like the next two.
- Decision: 2026-12-26 — A new chat is offered only when the conversation is gone or the agent says it cannot be resumed, not after other errors.
- Decision: 2026-12-26 — A tab whose leftover agent cannot be ended offers no new chat.
- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX, so the stopped chat follows its restored session screen. Figma does not draw a failed resume; it reuses the existing notice and button. Confirmed by Mansour.
- Risk to check early: how `codex exec resume` reacts to a conversation that is gone. If it starts a new one without an error, AgentPier must notice this itself.
