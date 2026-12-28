---
id: 20
type: story
title: "Read and write Persian right to left across AgentPier"
priority: high
invariants: ["INV-1", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: medium
---

# Read and write Persian right to left across AgentPier

## Description

**High priority.** Mansour can read and write Persian anywhere in AgentPier without changing the text direction by hand.

## Requirements

- **REQ-01** Detect direction for each paragraph on its own. A line wrap does not start a new paragraph.
- **REQ-02** Show Persian paragraphs right to left (RTL) and align them to the right, even when they start with a number or an English product name. Show English paragraphs left to right (LTR).
- **REQ-03** In mixed text, keep each language in its natural reading order. Keep numbers, links, paths, brackets and punctuation with the right words.
- **REQ-04** Keep code blocks left to right and left aligned, including blocks with Persian comments. Preserve indentation.
- **REQ-05** Apply these rules to all editable and displayed text across the app. Include the launcher, chats, drafts, history, search, tabs, side panels, settings, dialogs and previews.

## Invariants & Boundaries

- Keep prompt text out of preferences (INV-1). Keep the launcher working (INV-5).
- Preserve the original text when copying, sending and reopening it.

## Verification

1. Paste the following as three paragraphs into a chat. Check the first and last are right aligned and RTL. The middle one must stay LTR.

   > Codex نسخه ۲ را در فایل `src/main.swift` بررسی کن.
   >
   > Open the file and run the tests.
   >
   > ۱۲ تست (از ۱۵ تست) موفق بود.

2. Edit the middle paragraph. Check that the other two keep their direction. Repeat after sending and reopening the chat.
3. Between Persian paragraphs, show a fenced code block with an indented line such as `let count = 12 // تعداد`. Check its left alignment, indentation and LTR order.
4. Check the same rules in every area in REQ-05. For single-line fields, test each sample separately. Copy the text back and compare it with the original.

## References

- [Desktop app](../initiative-desktop-app/initiative-desktop-app.md)

## Notes

- Mansour requested full RTL support across the app and set high priority on 2026-12-28.
