---
title: 'See what changed and what ran'
type: feature
ticket: 2
created: '2026-12-27'
status: done
baseline_revision: 'f0a486731abb10cfc9d11be05fe43c361a938887'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md
  - _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/tickets/story-see-what-changed-and-what-ran.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E05-REQ-12, E05-REQ-13, E05-REQ-14, E05-REQ-15, E05-REQ-16, E05-REQ-17, E05-REQ-18, E05-REQ-19, E05-REQ-20, INV-1, INV-3, INV-5, OKR-1

**Problem:** An edit shows old and new text without line numbers, a command does not say how it ended, and every file read takes its own row. Mansour cannot review an agent's work in the chat at a glance.

**Approach:** Show each edited file as a card with a numbered diff, each command as a card with one state, and consecutive reads and searches as one row, for Claude and Codex, live and restored. Show the time taken when a live turn finishes.

## Boundaries & Constraints

**Always:**
- INV-1 (No stored prompts), INV-3 (Agent settings are read-only), INV-5 (Launcher keeps working).
- Diffs come only from what the agent sent.
- An edit that failed or was refused shows "Failed" and no line numbers or counts.
- Live and saved events go through the same mapping.
- Colours come from `Theme`.

**Never:**
- Read a changed file, or run Git, to make a diff.
- Change approval or question cards, answer formatting, or cards of other tools (web search, connected tools).
- Add the Changes panel, test totals, or edit/revert controls. Add a package.

**Decisions (Mansour, 2026-12-27):**
- States that Figma does not draw use only styles it already has, without a Stitch step: a quiet text row "Show 12 more lines" (and "Show less"), a "⋯" row for a gap, "Rename old → new" and "Delete path" in the header, a plain list under an open grouped row.
- The grouped row follows Figma's Claude screen (1:986) for both agents: check, text, arrow on the right. While a read runs, the running sign takes the check's place.
- A command card says "Run" before the command.
- Folder listings (`ls`, `ctx_tree`) join the grouped row with their own count: "Read 3 files, listed 2 folders".

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E05-REQ-12 | Several files | One Codex change, three files | Three cards, each with path from the project folder and own counts | — |
| E05-REQ-12 | New file | Claude: content, empty patch. Codex: bare content | "+5", lines 1 to 5 added | A final line break adds no line |
| E05-REQ-12 | Deleted, renamed | Codex `delete` with 4 lines; `update` with `move_path` | "-4" and the lines; old and new path | — |
| E05-REQ-12 | Failed or refused | Claude `is_error`; Codex `failed`, `declined` | Path and "Failed" only | — |
| E05-REQ-13 | Two places | Lines 10 (one added) and 80 | Both, a gap between, right old and new numbers | — |
| E05-REQ-14 | Limit | 20 and 21 diff lines | All, no control; 20 and a control naming 1 more | — |
| E05-REQ-15 | No diff | Missing or unreadable diff | Path alone, no "+0 -0" | Never drops the card |
| E05-REQ-16 | States | No result yet; ok; error; Stop or app closed | Running; Done; Failed; Stopped | — |
| E05-REQ-17 | Long output | `seq 1 500; exit 3` | Last 20 lines received, control for earlier ones | No output: no empty box |
| E05-REQ-18 | Group | Three reads, two searches | "Read 3 files, searched 2 patterns" | — |
| E05-REQ-18 | Order | Two reads, command, read, text, read | Three rows of reads, in order | — |
| E05-REQ-18 | Same file twice | Two reads of one path | "Read 1 file" | — |
| E05-REQ-18 | Failed read | Between two good reads | Own card with the error, not counted | — |
| E05-REQ-18 | lean-ctx | `lean-ctx read a`, `lean-ctx -c 'cat a'`, `ctx_read`, `ctx_search` | Counted as reads and searches | — |
| E05-REQ-18 | Folder listing | Three reads, `ls` of two folders | "Read 3 files, listed 2 folders" | — |
| E05-REQ-18 | Not only a read | `cat a && rm a`, a redirect, `$(…)`, a build | Command card | Unsure means command card |
| E05-REQ-19 | Format | 800 ms, 59.6 s, 72 s, 3,725 s | "1s", "1m 0s", "1m 12s", "1h 2m" | Stopped, failed or no time: no line |
| E05-REQ-20 | Same source | One turn, live and saved | Same cards, no time taken | — |

</frozen-after-approval>

## Code Map

All under `composer/Sources/AgentPier/` unless noted.

- `Workspace/ClaudeChat.swift:4` `ChatItem` -- today holds `toolName`, `input`, `output`, `failed`. `appendAssistant` and `applyToolResults` are shared by live and saved, but take only the message body.
- `Workspace/ClaudeChat.swift` `handle`, `case "result"` -- carries `duration_ms`; tools without a result are never closed here or in `finish`, so a stopped one stays "running".
- `Workspace/SessionHistory.swift:75` `codexItem` -- shared Codex mapping. Drops `diff`, `move_path`, `commandActions`. `load` marks tools without output as `unfinished` and `failed`; `parseClaude` drops `toolUseResult`.
- `Workspace/CodexChat.swift` `notified` -- copies fields item by item on update; `turn/completed` has `turn.durationMs`. `endTurn` marks running tools as failed.
- `Workspace/ChatView.swift` `ToolCard`, `CodeBox` (cuts at 4,000 characters), `row`, the `ForEach` over `chat.items`; `place.rows` is keyed by item id. `ToolCard` stays for other tools.
- `Workspace/Markdown.swift:343` `CodeSyntax.named`/`find` and `MarkdownView.swift:315` `color` -- reuse for added lines, by file extension.
- `Workspace/WorkspaceView.swift:392` `StateLabel` -- pattern and symbols for states.
- `DesignSystem/Theme.swift` -- lacks the added and removed tints (`success` and `error` at 8%).
- `Workspace/SelfCheck.swift:14` -- registers checks; lines 55, 582 and 685 expect the old text and `failed` for stopped tools.
- Do not change: `ApprovalRequest.blocks`, `ApprovalCard`, `QuestionCard`, `CodexRequest`.

Shapes, checked on 2026-12-27 (Claude Code 2.1.358, codex-cli 0.180.0):
- Claude: `toolUseResult` in saved files, `tool_use_result` in the stream (seen live on 2026-12-27). `structuredPatch[]` has `oldStart`, `newStart`, `lines` with a sign as first character. A new file has `type: "create"`, `content` and an empty patch.
- Codex: `changes[]` has `path`, `kind.type` (`add`, `delete`, `update` with `move_path`) and `diff`.
- Codex calls lean-ctx mostly as `lean-ctx -c '…'`, also several joined by `;`, also by full path; actions are then `unknown`.
- lean-ctx's `ctx_shell` does not report a failure at all. The `EXIT:N` lines in saved chats come from the agents' own `echo "---EXIT:$?"`.
- Claude reports a stopped command as a failed one (`is_error`). Only `tool_result_meta[].call_ended` (stream) or `toolCallEnded` (saved) says `stopped_during_run`. A refused edit has `is_error` and no such field.
- Codex writes `Moved to: <path>` after the last hunk of a renamed file, also when nothing else changed.
- Codex has no state for a stopped command: in an `interrupted` turn it can be saved as `failed` with exit code -1 or 143.

## Tasks & Acceptance

**Execution:**
- [ ] (partly done: Codex's refused edit and stopped command are missing) scratch folder only -- record, with made-up files, one refused edit, one stopped command and one normal edit for each agent, live and saved -- the ticket asks for it before the refused case is built; correct the Code Map if a shape differs
- [x] `Workspace/ToolActivity.swift` (new) -- plain types and pure functions: file edits with diff lines, parsing of both diff formats, command state, classification of reads and searches, grouping, time format -- one place for both agents
- [x] `Workspace/ClaudeChat.swift`, `Workspace/SessionHistory.swift`, `Workspace/CodexChat.swift` -- fill these types from live and saved events; replace the `unfinished` text by a stopped state; add the time taken -- E05-REQ-16, 19, 20
- [x] `DesignSystem/Theme.swift` -- add the two tints -- no raw colours in views
- [x] `Workspace/ToolCards.swift` (new), `Workspace/ChatView.swift` -- edit card, command card, grouped row, time line; group when drawing -- Figma nodes 14:1792, 1:3629, 1:986
- [x] `Workspace/SelfCheckTools.swift` (new), `Workspace/SelfCheck.swift` -- every matrix row, from recorded shapes with made-up text -- there is no test target

**Acceptance Criteria:**
- E05-REQ-13: WHERE a diff line is wider than the card, the edit card shall wrap it inside the card.
- E05-REQ-14: WHEN a diff of 5,000 lines is open, typing in the message box shall stay as fast as in an idle chat.
- E05-REQ-16: WHEN Mansour clicks a finished command card, AgentPier shall open or close its full command and output.
- E05-REQ-18: WHEN Mansour clicks a grouped row, AgentPier shall list each file and pattern, and close the list on the next click.
- E05-REQ-20: WHEN a chat saved before this change is opened, AgentPier shall show its edits, commands and reads as cards.
- INV-1: WHEN an agent has written a made-up word to a file, a search of `~/.config/session-composer/` shall not find it.
- OKR-1: Mansour's daily tally; not measurable in this build.

## Implementation Notes

- Recorded: Claude edit, refused edit, failed and stopped command, live and saved; Codex edit of four files, failed commands and reads, live and saved. Not recorded: a refused edit and a stopped command of Codex, because its usage limit was reached. These follow the `declined` state in Codex's own schema and the end codes in saved threads.
- A `ctx_shell` command shows "Failed" only if the last line of its output is a non-zero `EXIT:N`; otherwise "Done", even if it failed.
- An edit that still runs, or was stopped, shows "Running" or "Stopped" in place of its counts.
- A stopped read has its own card, like a failed one.
- Accepted: 2026-12-27 — Mansour tried recorded Claude and Codex chats in the scratch app, said "it works" and asked to ship it. That was before the four review fixes. NOT VERIFIED: live chats with either agent (Running, Stop, "Finished in"), a force-quit, typing in the real message box with a long diff open, Codex's refused edit and stopped command, the search for a made-up word after a live chat (INV-1), and the checksums of the agents' settings (INV-3).
- Observed on 2026-12-27, after the four review fixes and with `main` merged in (the code of `0d7cf9b`): `swift build` complete, `AgentPier --self-check` passed with exit 0, `./install.sh --yes --home <temporary folder>` exit 0, `./composer/scripts/build.sh --no-install` exit 0, and the bundle with `--agent claude` opened a window of 880 by 680 points. A start from cmux: NOT VERIFIED.

## Plan Change Log

## Review Triage Log

Pass 1, 2026-12-27, lens `quick`: high 0, medium 3, low 3, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| A Claude command lost in a crash turns from "Stopped" to "Failed" after the chat is resumed | medium | patch | `applyToolResults` accepts only values that begin with "stopped"; a saved chat of 2.1.358 has `end_unknown` with `is_error` |
| A Codex search without matches shows "Failed" and splits the row | medium | patch | `codexItem` treats every non-zero code as failed; `rg` and `grep` exit with 1 when nothing matches |
| A Codex command killed by itself shows "Failed" live, "Stopped" after a restart if its turn was stopped later | low | rejected | Real, but needs exit code 130, 137 or 143 and a later Stop in one turn; the fix needs new state |
| "Finished in" can stand above its message | low | rejected | Real only when a turn without any visible item follows a stopped or failed one; the fix needs to track each turn's message |
| Two Codex cases are not recorded, but the header of `SelfCheckTools.swift` says all shapes are | low | patch | Header corrected; the open recordings stay listed under Implementation Notes |
| No self-check draws a failed command without output | medium | patch | `checkStates` checks only the data; the box is hidden in `CommandCard` |

## Design Notes

- One Codex change stays one `ChatItem` with several file edits; the view draws a card for each. Live updates find items by tool id, so splitting them would break that.
- Items are classified when they arrive, not when drawn: `ChatView` redraws for every streamed piece.
- A command counts as a read or search only if every part of it is on a short list (`cat`, `head`, `tail`, `sed -n`, `rg`, `grep`, `ls`, `find` without actions) after lean-ctx is unwrapped.
- A command that the user refused says "Failed", like a refused edit. `ctx_shell` counts as a command. `ctx_edit` sends no diff and keeps its present card.
- A diff can have thousands of rows: draw them lazily.

## Verification

**Commands:**
- `cd composer && swift build` -- expected: no errors, no new warnings
- `cd composer && swift run AgentPier --self-check` -- expected: "Self-check passed."
- `./install.sh --yes --home "$(mktemp -d)"` and `./composer/scripts/build.sh --no-install` -- expected: exit 0; the bundle with `--agent claude` opens the launcher

**Manual checks:**
- `./composer/scripts/scratch-app.sh`: the ticket's "By hand" rows, and cards against Figma
