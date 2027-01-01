---
title: "Pasting a link onto selected words makes a hyperlink"
ticket: 26
status: done
interactive: true
review: "medium (story); none (follow-up)"
baseline_revision: "504fd0876c8f5991360c59a8503b42ba68669ee9"
---

# Result

A draft and a sent message hold `[words](address)`. The message box and the bubble show the words.
The side chat box now uses the same editor as the other message boxes.

## Verification & AC Proof

Commands: `cd composer && swift build` and `swift run AgentPier --self-check` (both passed after the last edit).
"Check" means `composer/Sources/AgentPier/Workspace/SelfCheck/SelfCheckLinks.swift`.
Paths below are under `composer/Sources/AgentPier/`. Nobody has used the running app by hand.

| ID | Implementation | Test | Observed result |
|---|---|---|---|
| REQ-01 | `Composer/PromptEditor.swift:413` | Check | Passed for a chat box. Codex chat, side chat and New chat paste: NOT VERIFIED |
| REQ-02 | `Composer/PromptEditor.swift:413` | Check | No link without a selection, over two lines, for other text and in code |
| REQ-03 | `Composer/MessageLinks.swift:29` | Check | The draft holds `[words](address)`. What a live agent receives: NOT VERIFIED |
| REQ-04 | `Composer/MessageLinks.swift:15` | Check | Brackets, `?` and `#` kept |
| REQ-05 | `Composer/PromptEditor.swift:443` | Check | Undo and redo passed |
| REQ-06 | `Composer/PromptEditor.swift:208` | Check | Edited words stay in the link |
| REQ-07 | `Composer/PromptEditor.swift:208` | Check | Text after the link is plain |
| REQ-08 | `Composer/PromptEditor.swift:190` | Check | A new box shows the link. Tab close, app quit: NOT VERIFIED |
| REQ-09 | `Composer/PromptEditor.swift:190` | Check | A box given the text shows the link. Arrow keys in the app: NOT VERIFIED |
| REQ-10 | `DesignSystem/TextDirection.swift:147`, `Workspace/ChatView.swift:274` | Check (parser); off-screen snapshot | Link clickable words; code stays as typed |
| REQ-11 | `Workspace/MarkdownView.swift` (`ReadingTextView`) | none | NOT VERIFIED (same handler as links in answers) |
| REQ-12 | `Composer/PromptEditor.swift:413` | Check | The whole link gets the new address |
| REQ-13 | `Composer/MessageLinks.swift:50` | Check | Words with brackets, backslashes and backticks come back unchanged |
| REQ-14 | `Composer/MessageLinks.swift`, `DesignSystem/TextDirection.swift:147` | Check (attribute in box) | Hover in the running app: NOT VERIFIED |
| REQ-15 | `Composer/PromptEditor.swift:455` | Check | Copy gives `[words](address)`, also for a part |
| Follow-up: move link in box | `Composer/PromptEditor.swift`, `Composer/MessageLinks.swift` | Check | Cut/paste and internal pasteboard read keep linked words visible and send one Markdown link |
| INV-5 | no launcher logic changed | `--self-check` | Passed |
| Unchanged | image paste, other Markdown, terminal tabs | `--self-check`; snapshot | Passed; `**reply**` shows as typed |

## Rulings

- Words inside inline code take no link: the address pastes as before. A link in code would reach the agent as text.
- A typed `[words](address)` shows as a link after its box reloads (tab switch, arrow keys).
- An address with unpaired brackets, `<`, `>` or `\` is percent-encoded. It leads to the same page.
- Copying from a sent message gives the words only, as for an agent's answer. REQ-15 covers boxes.

## Review

Medium, one fresh reviewer. Two defects confirmed and fixed with tests:

- A typed Markdown link earlier in the box made a paste replace the selected words with the address.
- The self-check could print the user's clipboard if link pasting failed.

Also added: the typing style now updates when a link is made with the words still selected.

Follow-up: a private pasteboard item now carries both Markdown and link identity. Cut/paste and internal drag restore the link attributes immediately.
