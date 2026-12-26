---
title: 'Codex asks first'
type: feature
ticket: '2'
created: '2026-12-26'
status: built
baseline_revision: 'def56e51ed8f5a6df0e74fb8c8da4c9cc5ed3ab4'
route: 'full'
route_source: 'auto'
risk: 'high'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/tickets/story-codex-asks-first.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E02-REQ-08, E02-REQ-09, E02-REQ-10, E02-REQ-11, E02-REQ-12, E02-REQ-13, E02-REQ-14, E02-REQ-15, INV-2, INV-3, INV-6, OKR-1

**Problem:** Codex never asks. A step beyond the project's limits just fails, and a question from Codex shows as plain text.

**Approach:** Ask Codex to send its requests to the user, show them in the existing card in Figma's look, and send back exactly the reply that its interface defines for each button.

## Boundaries & Constraints

**Always:**
- INV-2, INV-3, INV-6 hold.
- What cannot be shown completely is refused. Nothing is allowed without a press or key.
- Allow grants only what the card showed, for this request or turn. Deny grants nothing.
- Always Allow only for a command whose request offers more than Allow and Deny. Never send a lasting rule or `_meta.persist`.
- What Claude asks and what its answers do stays the same; only look and keys change.
- Subagents of a tab ask in that tab, because their requests come through its process.

**Never:**
- A setting for permissions, suggested replies for Codex, diffs or Markdown as Figma draws them (5.1, 5.2).
- Codex's experimental API option, a new dependency, or a change to the cmux launcher.
- Prompt or answer text in preferences.

**Decided by Mansour, 2026-12-26 (not drawn in Figma):**
- The approval card keeps Figma's layout. The reason goes below the title in quiet text, the folder below the box. Files and access get one labelled box each.
- Titles: "Allow Codex to run this command?", "… to type this into a running command?", "… to change these files?", "… to have more access for this turn?", "… to use plum: water_plants?". Claude: "Allow Claude to run this command?" for commands, otherwise "Allow Claude to use WebFetch?".
- When a question's card closes, the question with its choices stays in the chat as text, followed by the answer as Mansour's message.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E02-REQ-08, 09 | Open a conversation | Start, resume, reconnect | Asks for `on-request`, reviewer `user`, `workspace-write` | Codex reports something else: no turn, reason in chat, message back |
| E02-REQ-09 | Command, terminal input | Any length | Full text, folder, reason; host or extra access if named | No command, or access that cannot be read: refused, notice |
| E02-REQ-09 | File change | Add, change, delete, move; updated while open | Every file, latest version; a requested folder is named | Change not received: refused, notice |
| E02-REQ-09 | Wider access | Folders, patterns, network | Every entry | Unknown entry: refused, notice |
| E02-REQ-09 | Connected tool | Form without fields | Tool, message and the tool's inputs | Form with fields, website: declined, notice |
| E02-REQ-09, 11 | Two requests | Both open | One card at a time, answers by request number | None |
| E02-REQ-10 | Withdrawn | Resolved, turn over, Stop, process gone | Card and "Needs you" go | A question inside an answer stays when only the turn ends |
| E02-REQ-11 | Keys | Return, Esc in the empty message box | Allow, Deny | Repeat, modifier, unfinished accent, text, other focus: nothing |
| E02-REQ-12 | Always Allow | Command | `acceptForSession` | Ends with the process, also after Stop |
| E02-REQ-13 | Question in an answer | Answer or Skip | Sent as a message: joins the turn or starts one | A normal message or Stop closes the card |
| E02-REQ-13 | Question as a request | Answer or Skip | Reply by question ID; Skip replies without answers | Asks for a secret: refused, notice |
| E02-REQ-14, INV-2 | Unknown request, sign-in renewal | Any | Error reply, notice; the turn goes on | No file is opened |
| E02-REQ-15 | Note | Codex tab | "Codex can edit files in this project without asking" | Claude tab: no note |

</frozen-after-approval>

## Code Map

Paths under `composer/Sources/AgentPier/`.

- `Workspace/CodexChat.swift` -- `permissions`, `permissionNote`, `handle` (refuses all requests today; drops other threads), `replied` (`.start`, `.resume`), `notified`, `send`, `interrupt`, `finishStop`, `fail`, `disconnected`, `stop`, `allow`, `deny`.
- `Workspace/ClaudeChat.swift` -- `ApprovalRequest`; `allow`, `deny` and the process code must not change.
- `Workspace/ChatView.swift` -- `ApprovalCard`, `ToolDetail`, `CodeBox` (cuts at 4,000 characters: not on a card), `inputBar` (`onSubmit`, `onKeyPress` for Tab), `AccountButtonStyle` (add Secondary, shortcut, 32-point size), note below the box.
- `Workspace/SessionHistory.swift` -- `codexItem` shows a saved question as text already. `checkCodex` has the stub; its last case and the two `approvalPolicy` checks change.
- `Workspace/SessionStore.swift`, `TabState.swift` -- "Needs you" follows `approvals`. No change.
- `DesignSystem/Theme.swift` -- colours exist; Figma's radius 10 is `Radius.send`.

Measured 2026-12-26 with codex-cli 0.180.0, settings files unchanged:
- `accept` runs once and the next request asks again; `acceptForSession` covers the identical command; `decline` lets the turn go on. All three work although `availableDecisions` lists only `accept`, a lasting rule and `cancel`.
- Terminal input: same method, `kind: "writeStdin"`, own `approvalId`, `availableDecisions: ["accept", "cancel"]`. `command` holds the text.
- File: `item/started` has path, `kind` (`move_path`) and `diff` (whole text for a new file); then the request with `itemId` only, `reason: null`.
- Wider access: `permissions` has `network.enabled` and `fileSystem` (`read`, `write`, `entries`). Reply `{permissions: {}, scope: "turn"}` grants nothing.
- Connected tool: two requests, both forms without fields. Codex's own has `_meta.codex_approval_kind: "mcp_tool_call"` and `tool_params`; the tool's has `message` only. Reply `{action, content, _meta: null}`; `content: {}` with `accept`.
- Question: `agentMessage` with `questions: [{title, options}]`, once in `item/started` and again in `item/completed`, no deltas. A message answers it during the turn and after it. "No answer" as a message works.
- A subagent's request has the subagent's `threadId` and `turnId`.
- Not seen: a question as a request, and a network prompt. Built from the published interface.

## Tasks & Acceptance

**Execution:**
- [x] `Workspace/CodexChat.swift`, `ClaudeChat.swift` -- tracer bullet: reviewer `user`, its check, one command request to the card and back.
- [x] `Workspace/CodexChat.swift` -- other request kinds, refusals with notices, withdrawal.
- [x] `Workspace/CodexChat.swift` -- questions, both forms.
- [x] `Workspace/ChatView.swift` -- both cards and the note as in Figma; keys.
- [x] `Workspace/SessionHistory.swift` -- every "Self-check" row of the story, with made-up text only.

**Acceptance Criteria:**
- INV-3: WHEN Allow and Always Allow were used, `config.toml` and `rules` shall be unchanged.
- INV-6: WHEN a command is allowed in a tab, it shall run in the folder and account of that tab.
- E02-REQ-09: WHILE a card is open for two minutes, with the tab changed and the window minimized, the command shall not run.
- Claude: WHEN Allow, Always Allow, Deny, Answer or Skip is pressed in a Claude tab, the same reply as before shall be sent.

## Implementation Notes

- The self-check reads the card's content (`ApprovalRequest` blocks), not the drawn view. Keys and look are hand-checked.
- Hidden or text-reordering characters show as their codes on an approval card. Long text is drawn in pieces, because one very high text is not drawn.
- Stricter than the plan: a command without a folder is refused, and Always Allow is hidden when a request names a network host.
- "No answer" from Skip never returns to the message box; a real answer does.

## Plan Change Log

## Review Triage Log

Pass 1: 0 high, 0 medium, 7 low, 1 false, 0 maybe-false.

| # | Lens | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | quick | After Skip, Stop or a crash can put "No answer" into the message box | low | `deliver` puts it in `outbox`; `giveBack` returns every unconfirmed message to the draft. An answer such as "Coffee" should come back, "No answer" should not | patch |
| 2 | quick | Network access or extra folders from Codex's own settings are not checked | low | Real: with `sandbox_workspace_write.network_access=true` Codex reports `networkAccess: true`. It needs that setting in the account or a trusted project; `~/.codex` has none. The ticket names reviewer and approval mode only, and says own rules still apply | reject (out of scope), told to Mansour |
| 3 | quick | An open question hides a later approval | low | Real, but "one card at a time, oldest first" is the plan, the tab says "Needs you", and nothing runs. Showing the approval first would remove a half-typed answer and move the cursor to the box where Return allows | reject |
| 4 | quick | "Working…" is missing while Codex works behind a question | low | `ChatView` hides it for every card, but a Codex question does not block | patch |
| 5 | quick | The whole-folder box does not say how long the access may last | low | The interface says "for the remainder of the session (unclear if this is honored today)" | patch |
| 6 | quick | Answer and Skip do not count for the days log | low | Real only on a day without any typed message; E02-REQ-16 belongs to 2.1 and counts messages | reject |
| 7 | quick | The plan has no record of the hand checks | false | About the plan file, no defect in the code; the results are added below | reject |
| 8 | quick | The self-check covers a wrong reviewer only, not a wrong approval mode or sandbox | low | `opened` can vary the reviewer only, while `refusesToAsk` decides on three values | patch |

## Design Notes

- `ApprovalRequest` gets the card's content as data (title, reason, blocks), so the self-check can read what the card shows. Codex's own request number stays in `CodexChat`, unchanged, as number or text.
- Questions are mapped to the shape that Claude's card reads, so there is one question card.
- Answers to a question inside an answer go through `send`, so they are never lost and also show in the chat.
- Return on the card is handled before `onSubmit`, key-down only. A held key falls through to `send`, which ignores an empty message.

## Verification

**Commands** (in `composer/`):
- `swift build` -- expected: no errors
- `swift run AgentPier --self-check` -- expected: `Self-check passed.`
- `./scripts/build.sh --no-install` -- expected: bundle built
- `../install.sh --yes --home "$(mktemp -d)"` -- expected: finishes

**Manual checks:**
- The "By hand" rows of the story with real Codex, in a build with its own app ID and home folder, never the installed app. State what was not verified.

## Verification Results

2026-12-27, after the review fixes: `swift build`, `--self-check`, `build.sh --no-install` and `install.sh` in a temporary home pass. `config.toml` and the rules have the same checksums as before all trials.

By the builder with real Codex 0.180.0, before the review fixes, in a copy of the app with its own app ID and home folder, with scripted keys and clicks: edits, `ls` and a file in `/tmp` without a card; Deny, Allow, Always Allow for the identical command, again after a restart and in a second tab; a card open for two minutes with the tab changed and the window minimized; held Return, Shift-Esc, typed text, the answer field and another app in front; a patch with two files, denied; cards in two tabs; Stop; questions answered during and after the turn, own answer, Skip, closed by a message and by Stop; force-quit with open cards; a conversation started with approval `never`; both requests of a connected tool; Allow, Deny, Answer and Skip in a Claude tab.

By Mansour in the installed build with the review fixes, 2026-12-27, reported as working: Deny and Allow on a download with Esc and Return; a question with "Working…" beside it, then Skip and Stop; Return and Esc with the cursor in the terminal panel; folder and account in a tab of the second Codex account (INV-6); a command blocked by a Codex hook; both cards beside Figma.

Not verified:
- Always Allow in a Claude tab (never offered in the builder's test; its code is unchanged).
- Keys during an unfinished accent.
- In the app: terminal input, wider access, a network prompt, a question as a request (self-check only). The end of a 6,000-character command on the card was not looked at.

Known:
- A network prompt that names only a host and no command is refused.
- If the Codex settings of an account or a trusted project allow network access, Codex uses it without a card. `~/.codex` does not.
- A card that opens in a long chat does not always leave the newest message in view. Not checked whether this is older.
