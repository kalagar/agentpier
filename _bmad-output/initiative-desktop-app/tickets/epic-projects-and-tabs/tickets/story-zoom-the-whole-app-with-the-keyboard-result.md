---
title: "Zoom the whole app with the keyboard"
ticket: 7
status: done
interactive: true
review: "medium"
baseline_revision: "a1b3e6d967f17e38a3444be0a7545fad679c27da"
---

# Zoom the whole app with the keyboard: result

## How it was checked

"Self-check" is `cd composer && swift run AgentPier --self-check`; the cases are in `Workspace/SelfCheck.swift` (`checkZoom`). "Live" is a scratch copy of the app with its own home folder. A driver in that copy, which is not in the repository, sent keys and clicks and took screenshots. Agents were stubs. Source paths are relative to `composer/Sources/AgentPier/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E01-REQ-39 | `DesignSystem/Zoom.swift:29`, `DesignSystem/Zoom.swift:197` | Live: ⌘=, click plus | 110% each; text, icons, controls and spacing grow |
| E01-REQ-39, keys | `DesignSystem/Zoom.swift:53` | Self-check; live with posted key events | ⌘=, ⇧⌘+ and number pad + are one step. A real keyboard: NOT VERIFIED |
| E01-REQ-39, upper limit | `DesignSystem/Zoom.swift:29` | Self-check; live, 12 presses | Stops at 200%, plus is disabled, draft and shell get nothing |
| E01-REQ-40 | `DesignSystem/Zoom.swift:29` | Live: ⌘−, click minus | 90% by click; ⌘− goes down one step at a time |
| E01-REQ-40, lower limit | `DesignSystem/Zoom.swift:29` | Self-check; live, 15 presses | Stops at 70%, minus is disabled, draft unchanged |
| E01-REQ-39 and 40, there and back | `DesignSystem/Zoom.swift:29` | Self-check; pixel comparison with the baseline at 100% | Exact steps. New chat and a started chat differ only in the zoom control and the hint |
| E01-REQ-41 | `DesignSystem/Zoom.swift:29` | Self-check; live from 200%, 70% and 110% | 100%, also from Settings |
| E01-REQ-41, already there | `DesignSystem/Zoom.swift:29` | Self-check | Nothing changes and nothing is saved |
| E01-REQ-42, tabs and projects | `DesignSystem/Theme.swift` | Live, a chat, a new chat and a terminal, each in its own run | All scale. Switching between them and two projects at 130%: NOT VERIFIED |
| E01-REQ-42, open windows | `DesignSystem/Zoom.swift:74` | Live: zoom from the workspace, Settings and the sign-in window | The percentage is shared; workspace and Settings redraw together |
| E01-REQ-42, new window | `Workspace/WorkspaceController.swift:331` | Live at 130% | Settings and the sign-in window open larger, nothing cut. A new tab: NOT VERIFIED |
| E01-REQ-42, menus and cards | `Composer/ComposerView.swift:122` | Live at 150%, stub agent | Model, effort, suggestions, approval and question card fit. Account menu: NOT VERIFIED. Project menu checked at 200% |
| E01-REQ-42, launcher | `Preferences/PreferencesStore.swift:98` | Live, launcher with a saved 130% | Opens at 130%, saves 120%. Reopening the workspace after it: NOT VERIFIED |
| E01-REQ-42, restart | `Preferences/PreferencesStore.swift:98` | Launcher with a saved zoom; value in `preferences.json` after each run | Read and written. Quit and reopen of the workspace: NOT VERIFIED |
| E01-REQ-42, saved value | `DesignSystem/Zoom.swift:42` | Self-check | Missing, null, text, list and true give 100%; 0 and −50 give 70%, 9999 gives 200%, 113 gives 110%. Favourites are kept |
| E01-REQ-42, narrow window | `Workspace/ChatView.swift:30` | Live at 200%: workspace 640 × 540, launcher 600 × 560 | Controls wrap or scroll; send, stop, zoom and the project menu can be reached |
| E01-REQ-42, long names | `Workspace/WorkspaceView.swift` | Live at 200%, three tabs, long project name | Names are shortened, the zoom control stays |
| E01-REQ-42, window size | `DesignSystem/Theme.swift` | Live | Same frame before and after. Full screen: NOT VERIFIED |
| E01-REQ-42, draft | `Composer/PromptEditor.swift:96` | Live | Text, line break and selection stay; typing replaces the selected word |
| E01-REQ-42, input method | `Composer/PromptEditor.swift:96` | Live with marked text set by code | é appears and the zoom changed. ⌥E on a keyboard: NOT VERIFIED |
| E01-REQ-42, transcript | `Workspace/ChatView.swift:124` | Live, 60 answers, 8 zooms from the middle, also after scrolling back | The same passage stays in view; the message box keeps text and selection |
| E01-REQ-42, running answer | `Workspace/ChatView.swift:124` | Live, stub Claude, 7 zooms while it writes | No gap, stays at the end. Real Claude and Codex: NOT VERIFIED |
| E01-REQ-42, terminal input | `Workspace/TerminalHost.swift:26` | Live: `echo he`, 3 zooms, `llo` | Runs as `echo hello` |
| E01-REQ-42, running program | `Workspace/TerminalHost.swift:26` | Live: `stty size`, shell process id, `top` | 51 × 126, 39 × 101 at 130%, 51 × 126 again; same shell. An editor: NOT VERIFIED |
| E01-REQ-42, terminal text | `Workspace/TerminalHost.swift:26` | Live, `seq 1 200` | Earlier output is still there |
| E01-REQ-42, zoom control focus | `DesignSystem/Zoom.swift:197` | Live, click plus and minus from a draft | Cursor and selection stay. From a terminal: NOT VERIFIED |
| E01-REQ-42, held key | `Workspace/ChatView.swift:124` | Live, 7 steps in a row in a long chat | 0.7 to 0.8 s in a debug build. A key held for three seconds: NOT VERIFIED |
| E01-REQ-42, themes | no change | Live | Claude, Codex launcher and terminal keep their colours. A Codex tab: NOT VERIFIED |
| Design | `DesignSystem/Zoom.swift:197`, `Composer/ComposerView.swift:461` | Live at 1280 × 1024 | "− 100% +" is at the right of the title bar, left of the panel button. Figma was not available; comparison with the three frames: NOT VERIFIED |
| VoiceOver | `DesignSystem/Zoom.swift:197` | None | Labels and value are set. NOT VERIFIED |
| Other shortcuts | no change | Live: ⌘, ⌘J ⇧⌘M ⇧⌘E and ⌘F | Work. ⌘1, ⌘N, ⌘T, ⌘W and ⌘↩: NOT VERIFIED |
| INV-1 | `Preferences/PreferencesStore.swift:98` | Live, draft word searched in `preferences.json` | No match; `zoom` is the only new entry |
| INV-6 | no change | None | NOT VERIFIED with a live agent |
| INV-5 | `App/AppDelegate.swift` | `./install.sh --yes --home "$(mktemp -d)"`; `./composer/scripts/build.sh --no-install`; launcher with `--agent codex` in the scratch copy | Exit 0 twice. The launcher opens with Codex at the saved zoom. The launcher from the bundle and starting a session: NOT VERIFIED |
| OKR-1 | none | Daily tally by Mansour | NOT VERIFIED |

2026-12-27: Mansour tested the installed build by hand, reported that it all works, and had the story marked done. The rows above keep what this build itself verified.

## Rulings

- Ruling: the hint reads "⌘ + / ⌘ −  Zoom" - the ticket names the keys, and Figma was not available - one line to change.
- Ruling: menus and tooltips drawn by macOS keep their size, also the "+" menu and context menus - they are the Mac's own parts - own menus would be needed.
- Ruling: the disclosure arrow of a tool card and the panel button in the title bar keep their size - macOS draws them - own controls would be needed.
- Ruling: the sidebar keeps its width when the zoom changes - the user sets it by dragging - set the width at each zoom.
- Ruling: Settings and the sign-in window open larger above 100%, but do not change size while open - the ticket keeps the size of windows - remove `rect`.
- Ruling: a View menu names Zoom In, Zoom Out and Actual Size - Mac apps show their shortcuts there - remove the items.

## Review

Level: medium, one independent reviewer, two passes. Verdict: two low findings, both fixed. Three open points were tested live. `Workspace/SessionStore.swift` was not opened by the reviewer.

- Fixed: the README did not name the saved zoom and the shortcuts.
- Fixed: the default font of Settings and the launcher was set outside the view and did not follow the zoom.
- Tested: the passage also stays after scrolling away and back.
- Changed: cards use the measured height of the message box, so a long draft at 200% leaves all buttons in reach.

## Follow-up: cards in a chat

Mansour asked for this fix after the build. The baseline had both problems.

| Case | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| A card opens at the end of the chat | `Workspace/ChatView.swift:66` | Live, stub Claude; baseline measured the same way | The end stays in view: 0 points off, 324 before |
| A chat scrolled elsewhere | same | Live, window made lower with a card open | Not moved to the end |
| A long draft beside a card | `Workspace/ChatView.swift:34` | Live at 100% and 200% | 8 lines at 100%, about one before; 3 to 5 lines at 200% |
| A card with the suggestion list | `Workspace/ChatView.swift:29` | Live, 640 × 540 and 1200 × 728 (content size), 100% and 200% | Both share the room; send and stop stay visible |
| With the Codex note | `Workspace/ChatView.swift:95` | Live, the note forced in a stub Claude chat | Fits. A real Codex card: NOT VERIFIED |

Review: the same reviewer, one pass. One high and one medium finding, both fixed and tested live. The small edits after that pass were not reviewed again.

- Fixed: content higher than the tab could raise the measured height, which made the card larger again.
- Fixed: a card and the suggestion list together could push send and stop out of the window.
- Also fixed: the buttons of a question card stack where one line is too narrow.
