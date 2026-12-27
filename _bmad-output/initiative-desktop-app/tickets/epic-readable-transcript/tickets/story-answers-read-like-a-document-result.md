---
title: "Answers read like a document"
ticket: 1
status: done
interactive: true
review: "medium"
baseline_revision: "0f89e976091b0f643ac54e2b759502be448ae284"
---

# Answers read like a document: result

Answers and plans now show as formatted text, also while they are written. The system's Markdown parser reads them; there is no new package. Neighbouring paragraphs, headings and lists share one `NSTextView`. Tables and code scroll sideways in their own.

"Self-check" means `AgentPier --self-check`, exit 0, after the last edit. "Live" means a scratch copy of the app with a made-up conversation, a stub in place of Claude, and events sent inside the app. "Picture" means a rendered answer, compared with Figma by eye. The live checks ran before the review fixes, except the width and Tab checks.

Paths are under `composer/Sources/AgentPier/Workspace/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E05-REQ-01 | `Markdown.swift:202`, `MarkdownView.swift:267` | Self-check: kinds and order. Picture and live | Three heading sizes, grey indented quote, chips behind inline code. No Markdown signs |
| E05-REQ-02 | `Markdown.swift:202` | Self-check: start at 3, three levels, 300 items. Picture | Numbers start at 3; each level is further in |
| E05-REQ-03 | `Markdown.swift:293` | Self-check: `[x]`, `[X]`, `[ ]`. Picture | Green check or empty circle beside the number; the open step is grey |
| E05-REQ-04 | `MarkdownView.swift:532` | Self-check: alignment, short row, empty cells. Picture | As in Figma; missing cells are empty |
| E05-REQ-05 | `MarkdownView.swift:377` | Self-check: 12 columns, 300 characters. Live: scrolled both ways over a table | The table moved 120 points sideways, the chat did not. Vertical scrolling moved the chat. Real trackpad: NOT VERIFIED |
| E05-REQ-06 | `MarkdownView.swift:42`, `Markdown.swift:343` | Self-check: colours, no language, Rust, about 10,000 characters. Picture | Bar with name and Copy; all of the code shows |
| E05-REQ-07 | `MarkdownView.swift:55` | Live: Copy on the second of two blocks | The clipboard held the 300 characters of that block. A long block, and pasting in an editor: NOT VERIFIED |
| E05-REQ-08 | `Markdown.swift:53`, `Markdown.swift:115` | Self-check: cut after every character. Live: long answer, typing, Stop in a code block | No word is missing. Main thread gaps while typing: median 5 ms, longest 52 ms. The part stays as code after Stop |
| E05-REQ-09 | `MarkdownView.swift:149` | Self-check and live: which texts are links | Web links only. The click that opens the browser: NOT VERIFIED |
| E05-REQ-09, other links | `Markdown.swift:334` | Self-check: `file`, `ssh`, `javascript`, relative, e-mail | Normal text without a link |
| E05-REQ-10 | `Markdown.swift:318` | Live: image address on `http.server 8099` | "chart" shows as a link; no request |
| E05-REQ-11 | `Markdown.swift:115` | Self-check: HTML, footnote, unclosed `**`, `- [P1]: text` | Shown as written |
| Both agents | `ChatView.swift:199` | Code: both use the same view | Codex in the running app: NOT VERIFIED |
| Light and dark | none | none | Not applicable: the app is always dark (`AppDelegate.swift`) |
| Plan to approve | `ChatView.swift:551` | Code: the same view | On a real card: NOT VERIFIED |
| Selection | `MarkdownView.swift:92` | Self-check: copy across heading, paragraph and list. Live: drag in a table | Plain text with line breaks; cells are separated by tabs |
| INV-1 | none | Live: `grep -r` for a word of the answer in the state folder | No match |
| INV-5 | none | `./install.sh --yes --home <temporary folder>`, `./composer/scripts/build.sh --no-install`, bundle with `--agent claude` | Exit 0; the launcher window opened |
| OKR-1 | none | Mansour's daily tally | NOT VERIFIED |

Also NOT VERIFIED: real Claude and Codex answers, VoiceOver.

Accepted: 2026-12-27 — Mansour tried the installed build, reported "it works" and asked to ship it. The items marked NOT VERIFIED stay open.

## Speed

Debug build, 60,000 characters in a scrolling chat, 20 characters added each time: median 18 to 32 ms for each piece. The reviewer's optimised build: 5 ms for 100 KB of Swift code, 14 ms for 100 KB of prose. Slower: a numbered list of 20 KB (26 ms) and a table of 150 rows (55 ms), because both are read or drawn again as a whole.

## Rulings

- Ruling: levels 1 and 3 are 24 and 16 points - Figma draws only level 2 (20 points) - two numbers in `Theme.swift`.
- Ruling: a quote is grey and indented, without a bar - Figma draws none, and the ticket forbids new elements - a bar can be added later.
- Ruling: `---` is the hairline that the chat already uses - Figma draws none - one view to change.
- Ruling: Copy shows no "copied" sign - Figma draws none - the user must trust the click.
- Ruling: single line breaks of the agent stay - they showed before - an answer with hard-wrapped lines shows them.
- Ruling: check marks are SF Symbols, as in the rest of the app - Figma has Material icons - a small difference in shape.
- Ruling: the open part of a table's width goes to the first column; long columns wrap at 160 points or more before the table scrolls - Figma draws one table only - one number to change.

## Review

Medium, one independent reviewer. The fixes were tested, but not reviewed again.

- Fixed: text was cut off when the chat went back to an earlier width.
- Fixed: list items such as `- [src/a.ts]: deleted` disappeared, also in plans to approve.
- Fixed: a source line with a title was repeated under each paragraph that named it.
- Fixed: Tab in the message box could go to an answer, also in a hidden tab.
- Fixed: code without colours was drawn again in full for each new piece.
- Open, low: the slower numbered lists and tables under Speed.
- Found live and fixed: the line under a table's header was missing while the table was written.
