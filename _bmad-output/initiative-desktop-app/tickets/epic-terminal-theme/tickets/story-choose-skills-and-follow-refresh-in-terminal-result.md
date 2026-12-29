---
title: "Choose skills and follow refresh in Terminal"
ticket: 6
status: built
interactive: true
review: "medium"
baseline_revision: "0595db37e653161d4ccc37b5f6b17ff6da98dd3d"
---

# Result

In Terminal the suggestions menu shows the skills list from Figma, with loading, refreshing, empty, failed and outdated states. The list now tells a lookup with no answer from an empty list.

## Verification & AC Proof

`B` = `cd composer && swift build` (passed). `S` = `swift run AgentPier --self-check` (passed). `T` = the skills keyboard check run once with Terminal on (passed, temporary change). `R` = temporary offscreen renders of the menu with stub Codex skills.

| ID | Implementation | Command | Observed |
|----|----------------|---------|----------|
| E10-REQ-22 | `terminalRow`, `terminalBox` (Suggestions.swift:275, 368) | R, T | Name, description, path, duplicate names, selection bar and count show. The typed filter stays in the message field. Claude reports no source, so none shows. |
| E10-REQ-23 | `status`, `terminalHeader` (Suggestions.swift:238, 296), `failed` (:30) | B, S, R | All five states rendered. Failed, retried and empty are in the self-check. Outdated header rendered before the last line-limit change. |
| E10-REQ-24 | `accept` (Suggestions.swift:451) unchanged | S, T | Keyboard selection keeps the exact skill. No turn starts. |
| INV-1 to INV-7 | No new preference, credential or agent-setting write | diff read | No change to those paths. |
| OKR-1 | | | Interruptions to daily use: NOT MEASURED (not installed). |
| OKR-2 | | S | Lost tabs or conversations: none seen in the self-check. |
| Verification: Claude commands, delayed refresh across a project switch, theme switch with the menu open, VoiceOver, focus, zoom, live window | | | NOT VERIFIED. |

## Rulings

- An empty answer now replaces the old list, in both themes. Before, the old list stayed. Why: no skills is not a failure. Cost if wrong: a provider that answers empty by mistake clears the list until the next lookup.
- "[ try again ]" is a button that asks again. Why: Figma shows it and it uses the existing lookup. It has no `r` shortcut. Cost if wrong: remove one button.

## Differences from Figma

- A menu, not a full skills window. No "open file", "use in chat" button or new shortcuts: the story excludes them.
- No project, personal and plugin groups, per-group progress, "+ new" or "updated 2m ago".
- The selected row shows the description and path instead of a side panel.

## Review

- Level: medium, one independent reviewer. One finding, fixed: a filter with no match hid the refreshing, failed and outdated states. The reviewer did not see the fix. The self-check passed after it.
