---
title: "Return sends and Command-Return adds a line in every chat"
ticket: 22
status: built
interactive: true
review: "low"
baseline_revision: "8d52fbcefdbf161285119e93ab2372f7ac5f6818"
---

## Verification & AC Proof

Commands, run in `composer/` after the last edit: `swift build` (exit 0), `swift run AgentPier --self-check` (exit 0, "Self-check passed.").

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | composer/Sources/AgentPier/Composer/PromptEditor.swift, `insertNewline` without a chat | SelfCheckRecall, prompt field | Return and Shift-Return call submit. Live start: NOT VERIFIED |
| REQ-02 | unchanged chat and side chat Return | SelfCheckRecall, SelfCheckSideChat | Message sent. Codex chat by hand: NOT VERIFIED |
| REQ-03 | PromptEditor.swift `performKeyEquivalent`; Workspace/SideChatView.swift `CommandReturnNewLine` | SelfCheckRecall, SelfCheckSideChat | New line added, keypad Enter too in the running chat |
| REQ-04 | same | same | Nothing sent or started |
| REQ-05 | `hasMarkedText` guards | none for the new paths | NOT VERIFIED |
| REQ-06 | Composer/ComposerView.swift, PromptEditor.swift | source search | Hints name Return. Look in both themes: NOT VERIFIED |
| INV-5 | shared prompt field | SelfCheckRecall, prompt field | Launcher by hand: NOT VERIFIED |
| INV-7 | no resume code changed | self-check | Passed |

## Review

Level: low (two inline passes), not the default medium, because independent reviewers were not requested. Verdict: no defects found. Coverage gaps: the NOT VERIFIED rows above.

Ruling: Shift-Return on New chat now starts the chat - it matches a running chat - an early start if used for a new line.

