---
title: 'Conversations continue'
type: feature
ticket: '3'
created: '2026-12-26'
status: built
baseline_revision: '7bc215307207eb9ebc5b4719c329e194f7717346'
route: 'full'
route_source: 'pinned'
risk: 'high'
review: thorough
review_source: pinned
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-conversations-continue.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E01-REQ-10, E01-REQ-12, E01-REQ-30, INV-4, INV-5, INV-6, INV-7, OKR-2

**Problem:** After a crash, an agent can keep changing files unseen, its tab does not say that it was stopped, and a message sent to a conversation that is gone is lost.

**Approach:** Record each agent process that a chat starts. When the workspace opens, end the leftovers first, then mark stopped tabs as Figma draws them. When a conversation cannot be resumed, give the message back and offer a new chat.

## Boundaries & Constraints

**Always:**
- INV-4, INV-5, INV-6, INV-7 hold.
- End a process only if its number and start time match the record and the AgentPier that started it is gone. In doubt, leave it alone.
- Leftovers are gone, or their tabs are blocked, before any message can be sent.
- Records hold no prompt text. Conversation files are only read.
- Figma decides the look. Colours come from `Theme`.

**Never:**
- End processes by name, or signal a process group.
- Offer a new chat after a network error, usage limit or sign-out, for a missing folder or account, or while a leftover still runs.
- Clean up in launcher (`--agent`) or `--cli` mode.
- Suggested replies (1.4), Codex app-server chat (2.1), new Markdown rendering (5.1), a new dependency.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E01-REQ-10 | Closed while working | Crash or confirmed quit, busy or waiting for an answer | Tab and project say "Stopped"; chat ends with the line (agent, last recorded time), then the note | Kept over further restarts until a message is accepted |
| E01-REQ-10 | Next message | Message accepted in a stopped tab | Mark, sidebar state and note go away | A refused message keeps them |
| E01-REQ-10 | First message unanswered | Crash before the first answer | Unstarted tab with the text, no mark | Its leftover still ends |
| E01-REQ-10 | Idle, or tab closed with ⌘W and reopened | No turn running when the app closed | No mark | None |
| E01-REQ-12 | Gone at start | Conversation file missing | Reason and a "New Chat" button | Folder or account missing: names that, no button |
| E01-REQ-12 | Gone at send | Agent says that it cannot resume | Agent's reason, button, message back in the input before any newer text | Other errors: as today, no button |
| E01-REQ-12 | New Chat | Button clicked | New unstarted tab: same project, account, model, effort; unsent text moves there; nothing is sent | Old tab stays readable |
| E01-REQ-30 | Leftover | Recorded agent runs, its AgentPier is gone | Agent and all its child processes end before the window opens | Force after 5 s |
| E01-REQ-30 | Not ours | Outside agent, reused number, or a living second AgentPier | Keeps running | Record of a dead or reused number is deleted |
| E01-REQ-30 | Cannot end | Still there after the forced end | Tab says why, sends nothing, no button, text stays; record stays | Next start tries again |

</frozen-after-approval>

## Code Map

Paths under `composer/Sources/AgentPier/Workspace/`.

- `ClaudeChat.swift` -- one process per chat. `finish()` runs at stdout EOF; stderr arrives separately, so its text can come later.
- `CodexChat.swift` -- `AgentChat` protocol; one process per turn in `run`; `turnEnded()`.
- `SessionStore.swift` -- `Session.saved`, `urgentState`, `snapshot`, `keepTabsSaved`, `close`; `DeferredChat` (`restored`, `send`, `unavailable`, `closed`, `turn`, `items`).
- `SavedState.swift` -- `SavedTab`; `StateFile.folder` is the data folder.
- `WorkspaceController.swift` -- `start`, `unstartedSession`, `startChat`, `session(for:in:text:)`, `restore`.
- `TabState.swift` -- `TurnState.stopped` already gives "Stopped".
- `ChatView.swift` (`row`, `inputBar`), `WorkspaceView.swift` (creates `ChatView`), `SessionHistory.swift` (`selfCheck`).
- Do not change: launcher files, `install.sh`, history parsing (except which Codex errors count as missing, see Plan Change Log).

Measured 2026-12-26 (Claude 2.1.358, codex-cli 0.180.0):
- `exec` keeps the number of the started process. Both agents keep running after the app is killed during a command.
- Commands run in their own process groups, so follow parent numbers. Read the whole tree before the first signal.
- On SIGTERM both end their command and themselves: Claude in 2.9 s, Codex in 1.9 s.
- Claude, gone: `result` with `is_error` and `errors: ["No conversation found with session ID: …"]`, exit 1. No `result` text.
- Codex, gone: nothing on stdout, exit 1; stderr has a line `Error: thread/resume: thread/resume failed: …` after an unrelated line. No new conversation starts.

## Tasks & Acceptance

**Execution:**
- [x] `AgentRecords.swift` (new) -- one file `agents/<pid>.json` per agent: number, start time, owner number and start time, tab ID. Add after `process.run()`, delete when the process ends. `endLeftovers` ends all trees in parallel (SIGTERM, up to 5 s, SIGKILL for what still matches, 1 s) and returns the tab IDs it could not end. Read start times with `proc_pidinfo`; a zombie counts as gone. The signal function is a parameter for the self-check.
- [x] `ClaudeChat.swift`, `CodexChat.swift` -- take the tab ID, record the process, and report a failed resume with reason and unsent text, once stdout and stderr are both closed. Remove the returned message from the items. Show Claude's `errors` when `result` is missing.
- [x] `SavedState.swift`, `SessionStore.swift` -- optional `stopped` date in `SavedTab`: now while busy with a resumable conversation, else the restored date until a message is accepted. Save every 60 s while an agent works. `close` drops the date of a busy tab. `DeferredChat` shows the line and the note, keeps the date, and handles a failed resume. `urgentState` falls back to "Stopped" only for tabs with that date. Check the folder before a missing conversation.
- [x] `WorkspaceController.swift` -- call `endLeftovers` first in `start`; block the returned tabs, unstarted ones too; add the New Chat action.
- [x] `ChatView.swift`, `WorkspaceView.swift` -- line with rules on both sides, note, and notice with button, as in Figma nodes 1:2554, 11:338 and 8:366.
- [x] `SessionHistory.swift` -- self-check: reused number, living owner, child tree, cannot end, stopped date saved and cleared, closed busy tab, failed resume with text returned, no offer for a missing folder.

**Acceptance Criteria:**
- E01-REQ-30: WHEN no leftover runs, the workspace shall open without a delay.
- INV-5: WHEN AgentPier starts with `--agent`, it shall neither read nor end recorded processes.
- INV-7: WHEN a stopped tab is shown, AgentPier shall start no agent until Return is pressed.
- OKR-2: WHEN the workspace opens after a force-quit, it shall restore every tab and text as before.

## Implementation Notes

- Both chats also finish 2 s after stdout closes, in case a child process keeps stderr open.
- Children that survive the forced end get their own record, because their agent may be gone at the next start.
- codex-cli 0.180.0 answers `thread/read` on a gone conversation with "missing source rollout". `SessionHistory` now counts it as missing; Mansour allowed this one change to history parsing.

## Plan Change Log

- 2026-12-26: Mansour allowed one change to `SessionHistory.codex`: "missing source rollout" counts as a missing conversation. Reason: the row "Gone at start" was not met for Codex. Keep everything else in history parsing.

## Review Triage Log

| Lens | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|
| blind | Ready note with a missing folder | medium | `items` does not check `project.exists`; the note stands above "Folder not found". | patch |
| blind | Second message erases the stop mark | medium | Claude accepts a message while busy; `stoppedBefore` becomes nil before the failure arrives. | patch |
| blind | Mark and message lost on other early failures | low | A failed launch needs a missing `/bin/zsh` or folder, and the folder is checked first. After other errors the message stays visible in the chat; the intent says "as today". | reject |
| blind | Message to a restored chat can vanish in a crash | medium | `answered` is true for every restored chat, so the text is not kept as unsent. Was so before this change. | defer |
| blind | Commands survive an agent that is already gone | medium | Real, but the intent covers only a recorded agent that still runs. Measured: agents keep running while their command runs. | reject, outside the intent |
| blind | Closing a tab does not use the tree cleanup | maybe-false | SIGTERM ended command and agent in trials; not tried: close a busy tab, reopen and send within 3 s. `stop` is unchanged. | defer |
| blind | Start can wait about 6 s without a window | false | The intent asks for the end of leftovers before the window opens. Only after a crash with a leftover. | reject |
| blind | Undetermined or foreign agents are not blocked | medium | Probe: macOS answers EPERM for another user's process, which counts as unknown. A reused owner number then protects a leftover for ever. A living second copy is excluded by the intent. | patch |
| blind | Failure to record is silent | low | Needs a full disk or an unwritable data folder, where nothing else is saved either. | reject |
| blind | Stopped line has no date | low | `date: .omitted`; a stop on Friday reads as today's on Monday. Common, and a direct correction. | patch |
| blind | Sidebar mark cannot be dismissed | false | The intent keeps it until a message is accepted; closing the tab removes it. | reject |
| blind | New Chat can be clicked repeatedly | low | Each click adds an empty tab that closes with Esc. The intent keeps the old tab readable. | reject |
| blind | Riskiest paths have no check | medium | Same gaps as filed by verification-gap. | patch |
| edge | Second message before the failure | medium | As above. | patch |
| edge | Launch failure clears draft and date | low | As above: not reachable in everyday use. | reject |
| edge | Ready note with a missing folder | medium | As above. | patch |
| edge | Quit or crash before the failure is reported | medium | As above; not caused by this change. | defer |
| edge | Resumed process exits for another reason | low | As above; the intent says "as today". | reject |
| edge | Stopped line on a later day | low | As above. | patch |
| edge | Orphaned commands of a dead agent | medium | As above. | reject, outside the intent |
| edge | Child started within 50 ms of SIGTERM | low | Needs a new child in the last scan interval of an ending agent; the fix adds process suspension. | reject |
| edge | Owner number reused by another user | medium | Confirmed by probe, see above. | patch |
| edge | Record cannot be written | low | As above. | reject |
| edge | Claim: ends all trees | medium | As above: only trees of running agents. | reject, outside the intent |
| edge | Claim: date kept until accepted | medium | Same defect as the second message. | patch |
| edge | Claim: reported once both pipes close | low | The 2 s limit is in the implementation notes. Both agents write the reason before they exit. | reject |
| gap | Real failed-resume path is never run | medium | Pre-verified by the lens. | patch |
| gap | `AgentRecords.run` is not checked | medium | Pre-verified by the lens. | patch |
| gap | Blocked tab wiring is not checked | medium | Pre-verified by the lens. | patch |
| gap | New Chat is not checked | medium | Pre-verified by the lens. | patch |
| gap | `usable` for a blocked tab is not checked | medium | Pre-verified by the lens. | patch |
| gap | Other: ready note, missing folder | medium | As above. | patch |
| gap | Other: second message | medium | As above. | patch |
| gap | Other: no automatic check for `--agent` | low | Holds by reading, and the launcher was run by hand with leftovers present. | reject |
| intent | Codex gone at start is not recognised | medium | `SessionHistory.codex` lacks "missing source rollout". The approved plan forbids changes to history parsing. | patch, allowed by Mansour |
| intent | Commands that outlive their agent | medium | As above. | reject, outside the intent |
| intent | Ready note with a missing folder | medium | As above. | patch |
| intent | Gone conversation keeps the mark, hides the note | false | The note says "ready to continue", which would be wrong there. | reject |
| intent | Other errors clear the date | low | As above. | reject |
| intent | `thread/resume failed` could wrap a network error | maybe-false | If true, medium. Would settle it: resume a real conversation offline and signed out, and read the error. | defer |
| intent | Recording is best effort | low | As above. | reject |
| intent | Checks stop at the state model | medium | Same gaps as verification-gap. | patch |

## Design Notes

- Cleaning up before the window opens makes "before any message can be sent" true without a waiting state in every tab. Cost: about 3 s, at most 6 s, and only after a crash with a leftover.
- One file per agent lets two copies of the app share the folder without overwriting each other.
- A blocked tab reuses `DeferredChat`'s `unavailable`, which already refuses to run and keeps the text.
- "Cannot resume" is matched on `No conversation found with session ID` and `thread/resume failed`. If a later version changes the words, the tab behaves as today.

## Verification

**Commands** (in `composer/`):
- `swift build` -- expected: no errors
- `swift run AgentPier --self-check` -- expected: `Self-check passed.`
- `./scripts/build.sh --no-install` -- expected: bundle built
- `../install.sh --yes --home "$(mktemp -d)"` -- expected: finishes

**Manual checks:**
- Every "By hand" row of the story, in a build with its own app ID and home folder, never the installed app. State what was not verified.
