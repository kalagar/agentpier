---
title: "The launcher looks like Figma"
ticket: 6
status: built
interactive: true
review: medium
baseline_revision: "7118d053f6aa2602e4977259c484f789276df482"
---

## Decisions

- 2026-12-31, Mansour: keep the logo, provider colour and message box of frame 03a. Take the project rows, the Browse link and the footer hints from frame 09.
- The Start hint reads `↩`, not the frame's `⌘⏎` (story 22, REQ-06).
- Ruling: SF Symbols stay instead of the Figma icons - the whole app uses them - icon shapes differ slightly.
- Ruling: window stays 880×680, not 640 - the logo needs the height - 40 pt taller than the frame.
- Ruling: permission and branch controls stay - no frame draws them - none.

## Verification & AC Proof

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | ComposerView.swift, `KeyboardHints`, `RecentProjectsView` | Scratch launcher, screenshot | Matches the decided mix; Mansour's comparison NOT VERIFIED; light and Terminal looks NOT VERIFIED |
| REQ-02 | ProjectPicker.swift, `ProjectRow` | Scratch launcher with 6 projects, 2 favourites | One-line rows, star, "Show all 6" |
| REQ-03 | Unchanged | None | Starting Claude and Codex sessions NOT VERIFIED |
| INV-1 | No preference changes | Diff read | No new stored data; search by hand NOT VERIFIED |
| INV-5 | Unchanged | `./install.sh --yes --home "$(mktemp -d)"` | Exit 0 |

`swift build` and `swift run AgentPier --self-check` passed after the last edit.

## Review

Medium, one fresh reviewer.

- Fixed: the larger gap above the recent list also applied to the Terminal look.
- Rejected: Start hint should read `⌘⏎` - story 22 makes Return the send key.
- Fixed after the review, on Mansour's request (story 22 REQ-03, REQ-04, REQ-06): Command-Return still started the session in the launcher and on the New chat screen, and the New chat hint named it. A new self-check in `SelfCheckRecall` failed on both screens before the fix and passes now. Checked inline, no second reviewer.
