---
title: "Read and write long chats in Terminal"
ticket: 2
status: built
interactive: true
review: medium
baseline_revision: "f7155536fe16b515d86f29d9a12820b298caf6fa"
---

## Verification & AC Proof

Ran `swift build` and `swift run AgentPier --self-check` in composer. Both exited 0. The suite logged a sandbox extension warning and passed. Rendered MarkdownText, PromptEditor, AgentTile and IconButtonStyle offscreen from a temporary copy of the package, switching Default, Terminal, Default. The shell has no screen recording or accessibility permission, so the scratch app was not driven.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
| --- | --- | --- | --- |
| E10-REQ-07 | Theme.swift:141 | Offscreen render, self-check | Prose, headings, table and draft use mono in Terminal. Corners are square. Chat, search and pickers in the running app NOT VERIFIED. |
| E10-REQ-08 | Theme.swift:141, MarkdownView.swift:356 | Offscreen render | Prose wraps with even line spacing. Selection, increased zoom, narrow window and approval buttons NOT VERIFIED. |
| E10-REQ-09 | No change to focus, keys or labels | git diff | Keyboard and VoiceOver NOT VERIFIED. |
| E10-REQ-10 | Theme.swift:22, ChatView.swift:96, PromptEditor.swift:128 | Offscreen render | Text redrew in place and the draft text stayed. Scroll position, streaming and attachments NOT VERIFIED. |
| INV-1 | No preference writes added | git diff | No draft text saved. |
| INV-2 | No login code changed | git diff | Unchanged. |
| INV-3 | No agent settings code changed | git diff | Unchanged. |
| INV-4 | No restore code changed | Self-check | Passed. Forced quit NOT VERIFIED. |
| INV-5 | Launcher and installer unchanged | git diff | Unchanged. |
| INV-6 | No account or folder link code changed | git diff | Unchanged. |
| INV-7 | No resume code changed | git diff | Live resume NOT VERIFIED. |
| OKR-1 | Theme.swift:141 | Offscreen render | Daily use NOT VERIFIED. |
| OKR-2 | ChatView.swift:96 | git diff | Lost tabs or conversations count NOT VERIFIED. |

Figma has frames for the Default look only. Layout is unchanged; Terminal style comes from the tokens of 10.1.

## Review

Medium: one independent two-pass reviewer. No blocking defects. Fixed its one low finding (medium weight was drawn as regular in Terminal), then repeated build and self-check. No rejected findings.
