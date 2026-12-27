---
title: 'Codex cards are safe to answer'
type: bugfix
ticket: '3'
created: '2026-12-27'
status: done
baseline_revision: '979aa142d7c9d4e8b30b9f0e3cc28ed83b148c06'
route: 'full'
route_source: 'auto'
risk: 'high'
review: 'thorough'
review_source: 'pinned'
lenses_ran: ['adversarial', 'edge-case', 'verification-gap']
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/tickets/story-codex-cards-are-safe-to-answer.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity-retrospective.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E02-REQ-17, E02-REQ-18, E02-REQ-19, E02-REQ-20, E02-REQ-21, E02-REQ-22, E02-REQ-23, E02-REQ-24, INV-1, INV-3, INV-4, INV-5, INV-6, OKR-1

**Problem:** A card can be allowed unread, and a waiting card, a typed answer or a running subagent can be lost unnoticed.

**Approach:** Allow counts only for a card that was on screen, unchanged, for one second. Open cards and running subagents count when closing, quitting and stopping. A failed turn and a lost process are said out loud.

## Boundaries & Constraints

**Always:**
- INV-1, INV-3, INV-4, INV-5, INV-6 hold.
- Deny and Esc work at once, also during the pause and on a card that has just changed.
- What Claude asks, and which reply each button sends, stays the same.
- Closing the window while an agent works, with no card open, asks nothing.
- The pause and the typed answer also apply in a Claude tab.

**Never:**
- The retrospective's findings marked "Defer".
- A new visual element, a new tab state, or a new look for Allow during the pause.

**Assumptions, not confirmed by Mansour:** Allow looks the same during the pause. A question that arrives after the window was closed does not keep the app open once the turn ends.

## I/O & Edge-Case Matrix

The story's Verification table is the matrix; every row applies as written there.

</frozen-after-approval>

## Code Map

Paths under `composer/Sources/AgentPier/`.

- `Workspace/SessionStore.swift` -- `DeferredChat` is the one way from the view to both agents, so the pause is enforced there. `Session` gets the text for an open Codex card.
- `Workspace/ClaudeChat.swift` -- `ApprovalRequest` gets a version. The rest must not change.
- `Workspace/CodexChat.swift` -- `followRequests` (changed file, other threads), `updateBusy`, `interrupt`, `disconnected`, `notified` (`turn/started`, `turn/completed`), `expectReply`.
- `Workspace/ChatView.swift` -- reports when a card appears; `QuestionCard` keeps typed and chosen answers apart.
- `Workspace/WorkspaceController.swift` -- `confirmQuit`, `close`, `remove`, new `windowShouldClose`.
- `Workspace/SelfCheck.swift` -- new; the check moves here from `SessionHistory.swift` unchanged, then grows.

Recorded 2026-12-27 with codex-cli 0.180.0, seven runs, `config.toml` unchanged:
- A subagent has its own thread. `turn/started` and `turn/completed` arrive with that `threadId`, before and after the end of the main turn. The parent also gets a `subAgentActivity` item (`started`, `interrupted`, `completed`).
- A nested subagent is reported the same way and can outlive the subagent that started it.
- `turn/interrupt`, and an interrupt by the parent, end the subagent's turn at once (`interrupted`), but its command goes on.
- Closing Codex's input ends Codex within 0.1 s, and the subagent's command is gone one second later.

## Tasks & Acceptance

**Execution:**
- [x] `Workspace/SelfCheck.swift` -- move, nothing else, own commit.
- [x] `Workspace/CodexChat.swift`, `ClaudeChat.swift` -- card version; subagents; lost process; failed turn.
- [x] `Workspace/SessionStore.swift`, `ChatView.swift` -- pause; typed answers.
- [x] `Workspace/WorkspaceController.swift` -- questions before closing and quitting.
- [x] `Workspace/SelfCheck.swift` -- the story's self-check rows, each shown to fail without its rule.

**Acceptance Criteria:** the story's requirements E02-REQ-17 to E02-REQ-24, word for word.

## Implementation Notes

- The workflow's approval checkpoint was not held separately: Mansour approved starting this refined story, and the plan adds no decision to it. Built directly, without an implementation subagent.

## Plan Change Log

## Review Triage Log

One pass with three lenses, after the self-check first passed.

| # | Lens | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | adversarial, edge-case | The pause runs out behind a dialog or a covered window | medium | `ChatView` heard only of visibility, not of the window coming to the front | patch |
| 2 | adversarial | The clock can start while the card is hidden | medium | Same cause as 1 | patch |
| 3 | adversarial, edge-case | Command-Q is silent for a card that came after the window was closed | medium | The question was skipped for every closed window | patch |
| 4 | adversarial | A subagent interrupted by its parent can leave its command running, without Stop or a question | medium | Seen in the recordings: the turn ends, the command goes on | defer |
| 5 | adversarial | The question before closing names only the first card | low | Others were lost unnamed; it now says how many more | patch |
| 6 | adversarial, edge-case | Handling of `thread/closed` leaves a card open | low | Not required, and never seen in a recording | patch: removed |
| 7 | adversarial | Slow drawing uses up the pause, so a card is allowed unread | high | Confirmed in the app: a card of 60,000 lines blocked it for 10 s, and a second click made after 0.12 s allowed the card | patch |
| 8 | adversarial | Claude might ask while idle, and closing would not name that card | maybe | Not verified; the story covers Codex cards | defer |
| 9 | edge-case | A question after the window was closed is lost when the turn ends | low | The story's named assumption | reject |
| 10 | edge-case | A subagent's `turn/started` might arrive after its `turn/completed` | false | In no recording | reject |
| 11 | edge-case | A card can open while the question before closing shows | low | Needs both within seconds; the user has chosen to close | reject |
| 12 | verification-gap | The case for a withdrawn request depended on timing | medium | It could pass or hang by chance; it now waits for a signal | patch |
| 13 | verification-gap | Stop before Codex announces the turn was not covered | medium | Added | patch |
| 14 | verification-gap | The end of the process with only a subagent at work was not covered | medium | Added | patch |

## Design Notes

- A changed card keeps its id and gets a new version. Allow must name the version on the card; Deny needs only the id, so it still works at the moment of a change.
- Without a report from the view that the card is on screen, Allow does nothing. The clock starts once the card is drawn, and again when the tab or the window comes back to the front.
- Working means: the main turn, an unconfirmed message, or a subagent's turn. Stop always closes Codex, because an interrupted turn leaves its command running.
- After Mansour confirmed closing the window over a card, quitting does not ask about that card again. A card that came later is named on Command-Q.

## Verification

**Commands** (in `composer/`): `swift build`; `swift run AgentPier --self-check`; `./scripts/build.sh --no-install`; `../install.sh --yes --home "$(mktemp -d)"`.

**Manual checks:** the "By hand" rows of the story.

## Verification Results

2026-12-27, on the final code: `swift build`, `--self-check`, `build.sh --no-install` and `install.sh` in a temporary home pass. `~/.codex/config.toml` has the same checksum as before the recordings.

**Moved self-check:** the move is its own commit, a diff showed the same lines, and the check passed after it. One old line changed later, for E02-REQ-22: a question open when the process ends now also expects the reason.

**Each rule removed, one at a time, in a copy:** the self-check failed for all of them, 35 removals. One more removal changed nothing; that condition was redundant and is deleted. The rules in the view and the window (when the clock starts, the questions before closing) are not in the self-check.

**By the builder in a running copy of the app**, with its own app ID and home folder, a stand-in for Codex and simulated clicks and keys; three runs on the final code gave the same results:
- Allow and Return at once do nothing. A double-click and Return twice allow only the first card. Esc works within the pause.
- The pause starts again after another tab and after a dialog. The second click on the 60,000-line card no longer allows it.
- "Tea with milk" is kept and sent. Typed text, then a choice, sends the choice.
- Command-W, Command-Q and closing the window each name the open question, and Cancel keeps it. Confirmed for the window, the app ends without a second question.
- While a subagent works the tab says "Working", and Command-W asks. Stop gives "Stopped". Closing the window without a card asks nothing.

Not verified:
- Every "By hand" row of the story, by Mansour. No results were reported when Mansour had the story marked done on 2026-12-27.
- The final app with real Codex or real Claude. Real Codex was used for the recordings only.
- Two Codex accounts (no second account).

Known:
- Allow also does nothing for the first second after AgentPier comes back to the front.
- When the Mac is very busy the pause can last longer. One double-click about 1.6 s after the card appeared was ignored while other builds ran.
- Double-clicking Deny, or pressing Esc twice, also denies the next card.
