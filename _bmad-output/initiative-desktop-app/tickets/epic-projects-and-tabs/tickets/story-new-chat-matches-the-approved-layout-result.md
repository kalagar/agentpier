---
title: "New chat matches the approved layout"
ticket: 5
status: done
interactive: true
review: "medium"
baseline_revision: "3c08ced03f9783bb08546251e7baa7382a236f57"
---

# New chat matches the approved layout: result

## How it was checked

The app ran from a scratch copy with a separate home folder. A hook in that copy set the window size and sent clicks and keys; screenshots show the result. The hook is not in the repository. No message was sent to an agent. Source paths below are relative to `composer/Sources/AgentPier/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E01-REQ-33 (Claude frame) | `Composer/ComposerView.swift:116`, `:137`, `:207` | Window 1280 × 1024, compared with node 25:1724 | Sidebar 256, tab row 46, message box 624 × 162, controls 34, send 36. The box is 3 points lower than in the frame, because the native title bar is 52 high and the frame has 44. Mansour's comparison: NOT VERIFIED |
| E01-REQ-33 (Codex frame) | same | Codex tab at 1280 × 1024, compared with node 25:1780 | Same layout as the Claude tab, with the permission note below. Mansour's comparison: NOT VERIFIED |
| E01-REQ-33, sidebar | `Workspace/WorkspaceView.swift:63`, `:84`, `:99` | Two projects | New chat, projects, Settings, in this order |
| E01-REQ-33, many projects | same | 25 projects at 900 × 600 | "New chat" and "Settings" stay visible; the list is cut at Settings. Scrolling it: NOT VERIFIED |
| E01-REQ-33, New chat | same | ⌘N, and one click on "New chat" | Each opens one new tab with the cursor in the box |
| E01-REQ-33, no project | same | Started with no projects | "New chat" is disabled; "Add Project" is offered |
| E01-REQ-33, Settings | `Workspace/WorkspaceController.swift` | ⌘, and a click, in separate runs | The Settings window opens both times |
| E01-REQ-33, tabs | `Workspace/WorkspaceView.swift:202` | One, two and three tabs | Equal widths beside the "+" menu; the selected tab is tinted and underlined |
| E01-REQ-33, tab names | `Workspace/SessionStore.swift` (`title`, `isNew`) | New tabs and one restored chat | New tabs show the account name; the restored chat shows its title, state and account. The change on a first message: NOT VERIFIED |
| E01-REQ-33, tab state | `Workspace/WorkspaceView.swift:272` | Restored stopped chat | "Stopped" shows. Working, Needs you, Finished: NOT VERIFIED (need live agents) |
| E01-REQ-33, many tabs | `Workspace/WorkspaceView.swift:210` | Twelve tabs, then ⌘N | Tabs stay 170 wide; the row scrolls to the selected tab |
| E01-REQ-33, tab actions | `Workspace/WorkspaceView.swift:202` | ⌘T, then a click on the close button | The terminal tab opens, and the click closes it. Opening it from the "+" menu with the mouse: NOT VERIFIED |
| E01-REQ-33, long text | `Composer/ComposerView.swift:137` | 40 lines at 900 × 600 | The box stops growing and scrolls; its controls stay visible |
| E01-REQ-33, notes | `Composer/ComposerView.swift:324` | Codex account | The permission note shows below the box. Account that is not signed in: NOT VERIFIED |
| E01-REQ-33, key hints | `Composer/ComposerView.swift:413` | Esc in new chats | Only Start and Close are named. Close works; Start: NOT VERIFIED (sends a message) |
| E01-REQ-34 | `DesignSystem/Components.swift:171` | `swift run AgentPier --self-check`; window at 640 | Controls move to a second line and are complete. A 40-character account name is shortened in the middle only when it is wider than the box |
| E01-REQ-34, sizes | `Workspace/WorkspaceView.swift:60` | 1280, 900 and 640 wide; 600 high for the last two | Heading, box and controls are visible |
| E01-REQ-34, side panel | same | Panel at 900 wide, also after the sidebar was widened to 360 | Nothing is cut; the sidebar gives way |
| E01-REQ-34, hidden sidebar | same | Sidebar hidden and shown with the toolbar button | ⌘N works while hidden. ⌘, opened Settings after a click on the button; no screenshot confirms that the sidebar was hidden then |
| E01-REQ-34, menus | `Composer/ComposerView.swift` (`DropdownHost`) | Model and effort menus at 640 × 600 | Both are inside the window. The account menu was opened only at 1280 × 1024: narrow NOT VERIFIED |
| E01-REQ-34, keyboard | `Workspace/WorkspaceView.swift:340` | ⇧⌘M, ⇧⌘E, ⌘3 | The menus open, a digit chooses a model, and ⌘3 selects the third account. ⌘↩: NOT VERIFIED (sends a message) |
| E01-REQ-34, voice | no change of behaviour | None | NOT VERIFIED |
| E01-REQ-34, Esc | no change of behaviour | Esc in an empty chat and in one with text | The empty one closes; the one with text stays |
| E01-REQ-34, VoiceOver | labels and selected trait in the views | None | NOT VERIFIED |
| Draft and focus | no change of behaviour | Two drafts; changed tab and project | Text unchanged, cursor at its end |
| After a restart | no change of behaviour | Quit and reopened with two projects and drafts in two tabs | Projects, tabs, selection and texts are back. Three drafts: NOT VERIFIED |
| Suggested replies | no change of behaviour | None | NOT VERIFIED |
| INV-6 | tab and message box name the account | None | NOT VERIFIED with a live agent |
| INV-5 | `Composer/ComposerView.swift:29` | `./install.sh --yes --home "$(mktemp -d)"`; launcher with seven recent projects | Installer exit 0. The launcher shows the folder choice and recent projects, and fits its window. Starting a session from it: NOT VERIFIED |
| OKR-1 | none | Daily tally by Mansour | NOT VERIFIED |

2026-12-27: Mansour tested the installed build by hand, reported that it all works, and had the story marked done. The rows above keep what this build itself verified.

## Rulings

- Ruling: the work is on the branch `feat/new-chat-layout` - `main` is the default branch - rename or merge it.
- Ruling: effort chip, "+" and message box border keep the colours of today - S6 owns the accents - one more visible difference from the frame until S6.
- Ruling: "New Session" is now "New Chat" in the workspace menus - the sidebar says "New chat" for the same action - three strings to change back.
- Ruling: "Add project" moved from the toolbar to the "Projects" heading, as in frame 1:986 - with the sidebar hidden, only ⌘O and the menu add a project.
- Ruling: the smallest window is 640 wide, and 900 while the terminal panel is open - with less, sidebar and panel ran out of the window - opening the panel widens a narrow window.
- Ruling: the launcher keeps its width of 680 - it has one more control - none known.
- Ruling: ⇧⌘M and ⇧⌘E are new in the workspace - tooltips named them, but only the launcher had them - none known.

## Review

Level: medium, one independent reviewer, two passes. Verdict: one medium finding, now fixed. No coverage gaps in the assigned files.

- Fixed: with recent projects, the launcher content was higher than its window, and the key hints touched the lower edge. The reviewer expected a much larger overflow; the run showed about 13 points.
- Checked and rejected: a sidebar at its full width could cut content at 900 wide. In the run, the sidebar gave way.
- Rejected: `docs/index.html:288` still says "New session". That line is about the launcher, whose window keeps this name.
