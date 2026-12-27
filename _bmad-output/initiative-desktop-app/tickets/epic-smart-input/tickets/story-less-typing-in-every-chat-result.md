---
title: "Less typing in every chat"
ticket: 1
status: done
interactive: true
review: "medium"
baseline_revision: "b6a155737478235ef027278c350519961cfb95a4"
---

# Less typing in every chat: result

↑ and ↓ in an empty message box go through the messages of the open conversation. The box of a running chat is now the same `NSTextView` as in a new chat.

"Live" means a scratch copy of the app with made-up conversations and a stub in place of Claude, driven by posted key events. "Self-check" means `AgentPier --self-check`, exit 0. Its cases in `checkRecall` include the real `ChatView` in an offscreen window. Mansour also tried an installed build on 2026-12-27 and reported "it works"; that build did not have the two review fixes yet.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E04-REQ-04 | `composer/Sources/AgentPier/Workspace/SessionStore.swift:127` | Live: ↑ in two restored Claude tabs. Self-check: own messages only, several lines with code and emoji, refused message, suggestion | The last message shows with the cursor at its end. Each tab has its own. Nothing is sent |
| E04-REQ-05 | Same | Live: ↑ 150 times in a conversation of 301 messages, change of tab, moved cursor. Self-check: oldest message, same text twice | The order is right, and it stops at the oldest message shown. 150 presses took 0.9 s |
| E04-REQ-06 | Same | Live and self-check: ↓ on the newest message | The box is empty; another ↓ does nothing |
| E04-REQ-07 | Same, and `composer/Sources/AgentPier/Composer/PromptEditor.swift:192` | Self-check: typed text, changed and changed back, only spaces, ⇧↑, ⌘↑. Live: Undo | Only the cursor moves. One Undo empties the box |
| Command menu | `composer/Sources/AgentPier/Workspace/ChatView.swift:97` | Live: `/` typed, then `/cost` recalled | The menu opens for typed text only |
| Return, Tab, Esc | `composer/Sources/AgentPier/Workspace/ChatView.swift:223` | Live: send, suggestion, two permission cards. Self-check: ⌥Return | Return allows once, Esc denies once, Tab takes the suggestion |
| INV-1 | none | Live: searched the state folder after the run | `preferences.json` did not exist. Unsent text is in `drafts.json`, as before |
| INV-5 | `composer/Sources/AgentPier/Composer/PromptEditor.swift` | `./install.sh --yes --home <temporary folder>`, `./composer/scripts/build.sh --no-install`. Self-check: the prompt field without a chat | Exit 0. The arrows only move the cursor. The launcher itself: NOT VERIFIED |
| INV-7 | none | Live: ↑ in a restored tab, without Return | No agent started. The full minute of waiting: NOT VERIFIED |
| OKR-1 | none | Mansour's daily tally | NOT VERIFIED |

NOT VERIFIED one by one: a Codex tab in the running app, recall while the agent works, VoiceOver, ⌥↑ and the accent menu of a long press.

Accepted: 2026-12-27 — Mansour asked to merge the PR and mark the story as done. The items marked NOT VERIFIED stay open.

## Found while building

- A recalled message with several lines showed only its last one, because the box scrolled before it grew. Measured live: scroll offset 85 before the fix, 0 after. The self-check cannot reproduce it.
- The box did not grow when a narrower window broke the lines anew. Fixed; the self-check covers it.
- Text that the VS Code extension and the desktop app add to a conversation counted as typed. It is now left out of the chat, its title and the recall.

## Rulings

- Ruling: answers on a Codex question card are not recalled - they were not written in the message box - a user who wants one again must type it.
- Ruling: after a restart, only "No answer" is left out - Codex does not mark which messages were answers - other card answers can be recalled there.

## Review

Medium, one independent reviewer. No blocking defect. The fixes were tested, but not reviewed again.

- Fixed: a skipped Codex question was recalled as "No answer" after a restart.
- Fixed: a recalled message that came back from the agent was doubled in the box.
- Separate, older than this change: text that comes back, or sending, while an accent is unfinished can be lost or can reappear. The old text field did the same. Reproduced with marked text set from code only.
