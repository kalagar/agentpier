---
title: 'Codex answers live'
type: feature
ticket: '1'
created: '2026-12-26'
status: built
baseline_revision: '4130ddad117a288893b494194f23b2f42301739b'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/tickets/story-codex-answers-live.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E02-REQ-01, E02-REQ-02, E02-REQ-03, E02-REQ-04, E02-REQ-05, E02-REQ-06, E02-REQ-07, E02-REQ-16, INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7, OKR-1

**Problem:** A Codex answer shows only when it is complete, and no message can be sent before that.

**Approach:** Each Codex tab talks to its own `codex app-server` process instead of starting `codex exec` for every message.

## Boundaries & Constraints

**Always:**
- INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7 hold.
- What Codex may do stays as it is: approval `never`, sandbox `workspace-write`, same permission note.
- A message is shown in the chat or back in the input, never lost and never sent twice.
- Stopped tabs, leftover agents and gone conversations behave as they do today.
- A request from Codex that needs an answer is refused at once.

**Never:**
- Approval and question cards (2.2), suggested replies (1.4), new Markdown, diffs or cards (5.1, 5.2), images (4.2).
- Codex's experimental API option, a new dependency, or a change to the cmux launcher or Claude tabs.
- Run or resume Codex before a message is sent.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E02-REQ-01 | Live text | Text pieces, then the final message | One answer grows; the final text replaces it, nothing doubled | Unknown messages are skipped |
| E02-REQ-01 | Cards | Command, edit, connected tool, web search | Same cards as today, in order with the text | Failed or declined ones are marked |
| E02-REQ-02, INV-6 | Same choices | Every message, also after a restart | Account, folder, model and effort of the tab | No choice made: Codex's default, as today |
| E02-REQ-03 | Older conversation | Made by `codex exec` | Continues with its memory | Gone: reason, New Chat, message back |
| E02-REQ-04 | Stop | During text or a command | Within 2 s the turn ends and its commands are gone; text stays; "Stopped" | Turn already over: no error |
| E02-REQ-05 | After Stop | Next message | Same conversation; the old answer does not go on | Stopped before Codex saved anything: starts fresh, no "gone" notice |
| E02-REQ-06 | While working | Second message | Shows at once and joins the turn | Turn just ended: it starts the next turn |
| E02-REQ-06 | Refused | Codex answers with an error | Message back before newer text; reason shown | Running turn goes on |
| E02-REQ-07 | Process ends mid-turn | Killed or crashed | Reason, "Stopped", text kept; next message reconnects | No reason given: "Codex stopped before finishing." |
| E02-REQ-07 | Cannot start | Codex missing, or no reply for 20 s | Problem named, message back, tab usable | No New Chat button |
| E02-REQ-07 | Network, sign-out | Repeated error messages in one turn | One notice for each turn | Next message works afterwards |
| E02-REQ-16 | Days used | First message of a day | Date logged once | None |
| INV-4 | App dies while a command runs | Force-quit | No Codex process or command is left after reopening; tab "Stopped" | Leftover cleanup as today |

</frozen-after-approval>

## Code Map

Paths under `composer/Sources/AgentPier/`.

- `Workspace/CodexChat.swift` -- rewrite `CodexChat`; keep the `AgentChat` protocol, `ResumeFailure` and `permissionNote`.
- `Workspace/ClaudeChat.swift` -- pattern to follow: one process, pipes, buffer, 2 s fallback. Behaviour must not change.
- `Workspace/SessionHistory.swift` -- `parseCodex` maps the same item types as the live interface: share its mapping. `isMissing` knows the "gone" errors. Self-check: `checkAgentProcesses` has the stub pattern; it must stay first.
- `Workspace/SessionStore.swift` -- `DeferredChat` (`send`, `resumeFailed`, stop date), `Session.returnTexts`. `DaysLog` is already called there.
- `Workspace/WorkspaceController.swift` -- `startChat` passes `launchArguments`; app-server has no `--model`.
- `Workspace/AgentRecords.swift` -- `run(_:tab:)` starts and records the process. Do not change.
- `Workspace/ChatView.swift` -- `send` has a comment that is no longer true.
- `Providers/CodexProvider.swift` -- `AppServerSession` blocks and is for short calls; copy only its handshake.
- Do not change: `Composer/`, `SessionLauncher/`, `install.sh`, `launchArguments`.

Measured 2026-12-26, codex-cli 0.180.0:
- `initialize`, `initialized`, then `thread/start` or `thread/resume` (`excludeTurns: true`), then `turn/start` with `model` and `effort`. Connecting takes about 1 s.
- `turn/start` while a turn runs joins it and returns the same turn ID; right after the end it starts a new turn. So `turn/steer` is not needed.
- `turn/interrupt` ends the turn but leaves its command running. Closing the input ends the process and the command within 0.4 s; the next process resumed the conversation with its memory.
- After SIGKILL of Codex alone, its command goes on (as today).
- Late interrupt: error "no active turn to interrupt". Gone: "no rollout found for thread id …".
- `error` has `willRetry`; the final error comes again in `turn/completed` (`status: failed`). `warning` messages are about settings: hide them.
- A new conversation has no file yet when `thread/start` answers.

## Tasks & Acceptance

**Execution:**
- [x] `Workspace/CodexChat.swift` -- tracer bullet: one process for the tab, handshake, start or resume, one turn with live text, finished turn.
- [x] `Workspace/WorkspaceController.swift` -- pass model and effort as values.
- [x] `Workspace/SessionHistory.swift`, `CodexChat.swift` -- shared item mapping for live and restored cards.
- [x] `Workspace/CodexChat.swift` -- messages while working, Stop, reconnect, errors, refused requests.
- [x] `Workspace/CodexChat.swift`, `SessionStore.swift` -- a way to give a message back without ending the tab; the stop mark stays when nothing was accepted. "Gone" keeps using `onResumeFailed`.
- [x] `Workspace/ChatView.swift` -- correct the comment.
- [x] `Workspace/SessionHistory.swift` -- self-check every "Self-check" row of the story and every error row above, with a stub `codex` that speaks the interface, and made-up text only.

**Acceptance Criteria:**
- E02-REQ-01: WHILE a long answer arrives, typing in the input shall stay smooth.
- INV-3: WHEN a session with another model ends, `config.toml` shall be unchanged.
- INV-5: WHEN AgentPier starts with `--agent codex`, the launcher shall start the Codex CLI as before.
- INV-7: WHEN a restored Codex tab is shown, no Codex chat process shall start.

## Implementation Notes

- `thread/start` gets no `cwd`: with it, Codex writes the project as trusted into `config.toml` (INV-3). `thread/resume` gets it and leaves the file alone.
- Codex accepts a message into a running turn but forgets it if the turn is stopped first. So each message carries `clientUserMessageId`, and one that Codex has not repeated by then goes back to the input. Such messages are also saved as unsent text.
- `turn/interrupt` before `turn/started` fails while the turn goes on, so Stop waits for `turn/started`.
- Codex logs to its error output. Those lines are not shown as the reason for an end.

## Plan Change Log

## Review Triage Log

| # | Lens | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | quick | A message added to a turn that fails or is stopped before Codex's reply arrives is dropped | medium | `turn/completed` gives back only `.accepted` messages; the later reply has `id == lastTurn` and removes the `.sent` one without looking at how the turn ended. Real order in Codex not observed | patch |
| 2 | quick | A follow-up without a reply keeps the tab on "Working" | medium | The timeout in `request` runs once and returns while `currentTurn` is set; a `.sent` message then keeps `updateBusy` true and blocks `sendNext` | patch |
| 3 | quick | Other "not found" errors on resume count as "gone" | medium | `isMissing` accepts any "not found" or "not loaded"; with `thread/resume` that ends the tab, or starts a new conversation when nothing was saved. The measured error is "no rollout found" | patch |
| 4 | quick | `stop()` sends SIGTERM at once, so a command might survive | false | Measured before the build with codex-cli 0.180.0: SIGTERM ends Codex and its command within 0.4 s, like closing the input. Only SIGKILL leaves the command | reject |
| 5 | quick | The plan has no record of the manual checks | false | About the plan file and no defect in the code; the results are added below at the end of the build | reject |

## Design Notes

- Stop sends `turn/interrupt`, waits for the end of the turn (at most 1.5 s), then closes the input. The next message starts a new process and resumes. This is the only way without the experimental option that also ends commands.
- Consequence for 2.2: "Always Allow" ends with the process, so also after Stop.
- Messages sent before the conversation is ready wait in order.

## Verification

**Commands** (in `composer/`):
- `swift build` -- expected: no errors
- `swift run AgentPier --self-check` -- expected: `Self-check passed.`
- `./scripts/build.sh --no-install` -- expected: bundle built
- `../install.sh --yes --home "$(mktemp -d)"` -- expected: finishes

**Manual checks:**
- Every "By hand" row of the story with real Codex, in a build with its own app ID and home folder, never the installed app. Never sign out of a real account or change the Mac's network; state what was not verified.

## Verification Results

2026-12-26, after the review fixes: `swift build`, `--self-check` (three runs), `build.sh --no-install` and `install.sh` in a temporary home pass.

By the builder with real Codex 0.180.0, before the review fixes, through a scripted copy of the app without clicks: live text; a message joining the running turn; Stop during text and `sleep`; Codex killed and continued; a conversation from `codex exec`; two tabs with their folder, model and effort, also after a restart; force-quit during a command; conversation file moved away; writing outside the project; `config.toml` unchanged; an account without sign-in; the launcher window opens.

By Mansour in the installed build with the review fixes, reported as working: live text, a message while Codex works, Stop, an older chat, and network off.

Not verified:
- Signing out of a real account.
- Two signed-in Codex accounts side by side.
- Codex missing in the real app (stub only).
- Claude's approval card beside a working Codex tab. Suggested replies are not built yet.
- INV-1 with a made-up word, and the full minute of INV-7 (4 seconds were checked).
- Codex preselected in the launcher, and starting a session from it.
- The three rare cases of the review fixes with real Codex (stubs only).

Known: Codex does not save the partial text of a stopped answer, so it can be missing after a restart.
