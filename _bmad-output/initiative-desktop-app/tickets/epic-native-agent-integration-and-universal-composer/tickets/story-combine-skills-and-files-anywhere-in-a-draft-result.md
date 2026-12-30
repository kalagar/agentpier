---
title: "Combine skills and files anywhere in a draft"
ticket: 3
status: done
interactive: true
review: "medium"
baseline_revision: "1df1840d3df9e0b5ecb8a4a5c79a41cf7dd2a334"
---

# Combine skills and files anywhere in a draft: result

A Codex message can now name several skills, each chosen at the cursor. Each named skill goes once with the turn.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier`. "Self-check" is `cd composer && swift run AgentPier --self-check`, which ends with "Self-check passed.". It uses a simulated Codex. No real turn was sent. The installed Codex is codex-cli 0.180.0. The scratch app was not used by hand.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E09-REQ-07, Anywhere | Workspace/ProjectFiles.swift:14, Workspace/Suggestions.swift:185 | Self-check: `$` words at the start, mid-text, after `(`, `[`, `{`, a line break and emoji; key events in both editors | The list opens; not inside a word, a web address or an email address |
| E09-REQ-07, Both editors | Workspace/Suggestions.swift:184, Composer/PromptEditor.swift:114 | Self-check, new tab and later message, also a new tab switched from Copilot | Same rule in both |
| E09-REQ-07, Claude | Workspace/Suggestions.swift:184 | Self-check of the command matcher | No list for `/` mid-message |
| E09-REQ-08, Replace one word | Workspace/Suggestions.swift:463 | Self-check with Return and Tab | Only the `$` word changes. Click: NOT VERIFIED |
| E09-REQ-08, Cursor | Workspace/ProjectFiles.swift:57 | Self-check after Tab | Cursor follows the name and one space |
| E09-REQ-08, Keep the rest | Workspace/ProjectFiles.swift:70, Workspace/Attachments.swift:245 | Self-check | Other text and skills stay; the image goes with the turn |
| E09-REQ-08, Same name | Workspace/Attachments.swift:245 | Self-check with key events | Only the later choice |
| E09-REQ-08, Undo | Workspace/ProjectFiles.swift:70 | Self-check calls Undo and Redo on the editor's Undo manager | Word and choice go back and return. Cmd+Z by hand: NOT VERIFIED |
| E09-REQ-08, Undo same name | Workspace/ProjectFiles.swift:70 | Self-check, Undo manager | The earlier choice is back. Send after Cmd+Z by hand: NOT VERIFIED |
| E09-REQ-08, Keys | Workspace/Suggestions.swift:185 | Self-check with key events: arrows, Escape, typing on | List moves, closes and returns |
| E09-REQ-08, Reopened list | Workspace/Suggestions.swift:227 | Self-check with key events | The chosen `review` stays chosen |
| E09-REQ-08, No send | Workspace/Suggestions.swift:463 | Self-check | No `turn/start`; the chat has not started |
| E09-REQ-09, Send each once | Workspace/CodexChat.swift:560 | Self-check: one name twice, two skills, `@` file, image | One turn with two skill paths |
| E09-REQ-09, Visible text | Workspace/CodexChat.swift:560 | Self-check | The whole text is sent |
| E09-REQ-09, Removed | Workspace/Attachments.swift:257 | Self-check | Only the other path |
| E09-REQ-09, Name returns | Workspace/Attachments.swift:254 | Self-check, typed text in the editor | The chosen skill counts again. Real paste: NOT VERIFIED |
| E09-REQ-09, Whole word | Workspace/Attachments.swift:237 | Self-check of accepted and rejected forms | As specified |
| E09-REQ-09, Typed only | Workspace/SessionStore.swift:169 | Self-check, typed name and recalled message | No reference |
| E09-REQ-09, Not a skill | Workspace/Attachments.swift:237 | Self-check | No reference |
| E09-REQ-09, Comes back | Workspace/SessionStore.swift:179 | Self-check: refused, stopped, ended early, not started, conversation gone | Text, image and both skills are back |
| E09-REQ-09, Merged names | Workspace/Attachments.swift:261 | Self-check | The lower `review` wins |
| E09-REQ-09, Account or folder | Composer/ComposerModel.swift:223, Composer/ComposerModel.swift:261 | Self-check, also Undo after a folder change | No reference |
| OKR-1 | as above | Self-check | Supports the outcome; ten working days are for the daily tally |
| INV-1 | Workspace/SavedState.swift:117 | Self-check, one chosen skill | Its path is not in `drafts.json`. Two skills and a real quit: NOT VERIFIED |
| INV-2 | no login code changed | Diff read | No change |
| INV-3 | no settings code changed | Diff read | No change |
| INV-4 | Workspace/SessionStore.swift:76 | Self-check, close and reopen | Text and skill are back |
| INV-5 | SessionLauncher/SessionLauncher.swift:11 | `./install.sh --yes --home "$(mktemp -d)"`; `./composer/scripts/build.sh --no-install`; self-check of the launcher list | Both exit 0; the launcher list is as before |
| INV-6 | Composer/ComposerModel.swift:261 | Self-check, account change | No skill from the other account |
| INV-7 | Workspace/SessionStore.swift:179 | Self-check | Returned messages wait; nothing is sent |

## Rulings

- Ruling: chosen skills are cleared when the message is sent, and when `/usage` or `/mcp` takes its place - those end the message - a skill must be chosen again.
- Ruling: an earlier message from the arrow keys clears the chosen skills - it counts as typed text - a skill must be chosen again.
- Ruling: Undo after an account or folder change brings back the text only - no skill of the earlier account may return - none.

## Review

- Level: medium, one fresh reviewer. One finding, confirmed, fixed, with a check that failed before the fix: a new tab that opened on Copilot and was switched to Codex had no text view for the list (Composer/PromptEditor.swift:114).
- The reviewer could not settle whether an Undo step outlives a new tab's message box. A small script showed that Undo crashes on a freed target. Fixed (Workspace/ProjectFiles.swift:54), with a check that fails without the fix.
- Rejected findings: none.
- Coverage gaps: the reviewer read the self-checks only in part. The two fixes were not reviewed again.

## Follow-up: files after an account switch

Mansour asked for this fix, which is outside the story's requirements. A new tab that opened on Copilot and was switched to another account took no pasted or dropped files (composer/Sources/AgentPier/Composer/PromptEditor.swift, `connectFiles`). The self-check failed before the fix and passes after it: drop types are registered, a pasted image is attached, and Copilot takes none again. A real drag by hand: NOT VERIFIED. Review: read by the author only.

## Hand check

- 2026-12-30: Mansour ran the seven hand checks (skill click, send with skills and files, Cmd+Z, same name, cut and paste, quit and reopen, switched new tab) on a build of main and reported "All passed". This covers the NOT VERIFIED items above.
- Correction, 2026-12-30: chosen skills are not saved across a quit, only the text is (`SavedDraft.skills`, composer/Sources/AgentPier/Workspace/SavedState.swift). The quit and reopen check as written expected both skills back, so it proves only that no path is saved. "Keep suggestions current across accounts and projects" handles the relaunch.
