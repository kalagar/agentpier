---
title: "Tabs look like the tab states design"
ticket: 13
status: done
interactive: true
review: "medium"
baseline_revision: "a064ed009bf8b7392938f200637d6268eec14005"
---

# Result

The tab strip follows Figma's component "Tab". Clicks, widths and the VoiceOver label are in the self-check. This session could not capture the screen or send clicks to the running app, so the checks by hand stay open.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | WorkspaceView.swift:337 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Logo, title and state on one line |
| REQ-02 | WorkspaceView.swift:392 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Claude and Codex logos in the account's colour. Colour change in Settings: NOT VERIFIED in the running app |
| REQ-03 | WorkspaceView.swift:337 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed); values from Figma node 10:295 | 32 pt high, radius 8, padding 12, gap 8. Comparison by eye: NOT VERIFIED (Mansour) |
| REQ-04 | WorkspaceView.swift:346 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Selected tab has the lighter fill |
| REQ-05 | WorkspaceView.swift:387 | None | NOT VERIFIED in the running app |
| REQ-06 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Progress icon and "Working" |
| REQ-07 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Semibold title, "Needs you" in the warning colour |
| REQ-08 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Green check and "Finished" |
| REQ-09 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | No state on an idle tab |
| REQ-10 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Stop icon at 230 pt tab width; the word goes at that width with a long title (REQ-13) |
| REQ-11 | WorkspaceView.swift:345 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Dimmed in the background, normal when selected |
| REQ-12 | WorkspaceView.swift:418 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Terminal icon, title, "Running". "Ended": NOT VERIFIED in the running app |
| REQ-13 | WorkspaceView.swift:401 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) at 100% and 200% | Long titles end in "…"; the state's icon stays |
| REQ-14 | WorkspaceView.swift:366 | `AgentPier --self-check` (`checkTabStrip`) | VoiceOver label names the account. Tooltip on screen: NOT VERIFIED in the running app |
| REQ-15 | WorkspaceView.swift:439 | `AgentPier --self-check` (`checkTabStrip`) | Label is "title, state, account", also when idle. With VoiceOver: NOT VERIFIED in the running app |
| REQ-16 | WorkspaceView.swift:349 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Border in the account's colour |
| REQ-17 | WorkspaceView.swift:349 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Full when selected, 55% otherwise |
| REQ-18 | WorkspaceView.swift:349 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Neutral border |
| REQ-19 | WorkspaceView.swift:337 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | No tint, no underline |
| REQ-20 | WorkspaceView.swift:290 | `AgentPier --self-check` (`checkTabStrip`) and render | One tab fills the strip; more share it equally |
| REQ-21 | WorkspaceView.swift:290 | `AgentPier --self-check` (`checkTabStrip`) | Never below 140 pt |
| REQ-22 | WorkspaceView.swift:290 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | Six tabs in 640 pt scroll |
| REQ-23 | WorkspaceView.swift:314 | Rendered the real `TabRow` off-screen with stub chats (temporary code, removed) | The last, selected tab is in view. Selecting with ⌘K: NOT VERIFIED in the running app |
| REQ-24 | WorkspaceView.swift:449 | `AgentPier --self-check` (`checkTabStrip`), with real window events | Middle click closes a background, terminal and selected tab without selecting; empty strip and beside "+" do nothing. ⇧⌘T: NOT VERIFIED in the running app |
| REQ-25 | WorkspaceController.swift:52 | Code path only | Same `close` as the close button. The dialog: NOT VERIFIED in the running app |
| INV-5 | No launcher code changed | `./install.sh --yes --home <temp>` | Exit 0. Opening the launcher: NOT VERIFIED |
| INV-6 | No launch code changed | None | `$CLAUDE_CONFIG_DIR` in a tab: NOT VERIFIED |

## Rulings

- Ruling: The state's word shows while the title keeps its full width or 120 points, whichever is less - a long title would otherwise always hide the word - a different limit is one number.
- Ruling: The stopped state's word and icon are muted only in the background - on the selected fill, the muted colour has too little contrast - Figma draws only the background case.
- Ruling: A terminal's title uses the system font, not the monospaced one of the component sheet - the app's title is "Terminal", not a shell's name, and Figma's main workspace draws it so - one font to change.
- Ruling: A narrow terminal tab shows no state, because it has no state icon; its tooltip and VoiceOver label do - REQ-13 hides the word - an ended shell is less visible than before.

## Review

Level: medium, one independent reviewer. No correctness defects. Two low findings, both fixed: the terminal's tooltip now names the shell's state, and a comment named a constant that does not exist. No findings rejected.

Found and fixed while testing: the close button reacted only on its glyph; now its whole area does.
