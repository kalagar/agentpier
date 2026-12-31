---
title: "Read and write Persian right to left across AgentPier"
ticket: "20"
status: done
interactive: true
review: "medium"
baseline_revision: "44eec9871ecfb24b28c546151869f433b5652e5e"
---

The rule is in `composer/Sources/AgentPier/DesignSystem/TextDirection.swift`: a paragraph is
right to left when at least a third of its words are Persian. Code and paths do not count.

## Verification & AC Proof

| ID | Implementation | Executed test | Observed result |
|---|---|---|---|
| REQ-01 | `TextDirection.apply` | `--self-check` (`checkTextDirection`) | Pass: the three sample paragraphs read RTL, LTR, RTL |
| REQ-02 | `TextDirection`, `DirectedText`, `MarkdownView.swift` | Offscreen renders of chat bubble, answer, list, table, notice | RTL and right aligned. Palette rows, tabs and chips get reading order only |
| REQ-03 | `TextDirection.of` | Same renders | Names, paths, brackets and Persian digits sit with the right words |
| REQ-04 | `MarkdownStyle.code`, `DirectedText(code:)` | Render of a fenced block with a Persian comment | LTR, indentation kept |
| REQ-05 | Message box, answers, fields, labels | Build, self-check | Partly: see Not covered |
| INV-1 | No preference is read or written | Diff review | Pass |
| INV-5 | Launcher uses the same `PromptEditor` | `swift build`, self-check | Builds. Launcher not driven by hand |

`swift run AgentPier --self-check` passed (exit 0).

NOT VERIFIED (hand checks in the running app): typing and editing Persian in the message box
and in single-line fields, a field after it loses focus, send and reopen, copy and compare,
the launcher, the Terminal theme.

## Not covered

- The shell terminal (SwiftTerm has no right-to-left support), the diff web view, and pages
  shown in the browser tab.
- A diff line with Persian has no code colours.
- File names and rows of read and search tool calls.

## Review

Medium, one independent reviewer. Fixed: direction of Persian with many English names, table
cells with inline code, lost selection, prefilled fields, baseline, colour and bold of Persian
text, right alignment of question and approval cards, several labels, empty message box.

## Closing

Marked done by Mansour on 2026-12-31. The hand checks listed as NOT VERIFIED have no record.
