---
id: 7
type: story
title: "Zoom the whole app with the keyboard"
parent: epic-projects-and-tabs
covers: ["E01-REQ-39", "E01-REQ-40", "E01-REQ-41", "E01-REQ-42"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md"]
after: [6]
refined: true
hitl: true
risk: medium
---

# Zoom the whole app with the keyboard

## Description

Mansour makes everything in AgentPier larger or smaller with ⌘+, ⌘− or the buttons in the title bar. ⌘0 goes back to 100%.

- **What scales:** text, icons, controls and spacing, in chats, terminals, menus, settings, the sign-in window and the launcher.
- **Steps:** 10 points each, from 70% to 200%.
- **One zoom for the whole app:** it is the same in all windows, tabs and projects, and it is remembered after a restart.
- **Nothing is lost:** the cursor, the draft, the place in the chat and the program in the terminal stay as they are.
- **Little room:** crowded controls wrap. The window keeps its size.
- **Not scaled:** the Mac's own parts, such as the menu bar, the window buttons, the folder chooser and warning dialogs. The text version of the launcher follows the terminal it runs in.

## Requirements

- **E01-REQ-39 — Zoom in:** WHEN Mansour presses ⌘+ or clicks plus, AgentPier shall increase the app scale by one step.
- **E01-REQ-40 — Zoom out:** WHEN Mansour presses ⌘− or clicks minus, AgentPier shall decrease the app scale by one step.
- **E01-REQ-41 — Reset:** WHEN Mansour presses ⌘0, AgentPier shall return to 100% across the app.
- **E01-REQ-42 — Shared scale:** AgentPier shall use the same scale in all current and newly opened app windows, show the current percentage in the workspace and keep controls reachable without losing focus, draft text or terminal input.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the look at 100%.
- Must not change: existing shortcuts, and the colours from "Each tab follows its provider".
- Zooming never starts, stops or restarts an agent or a shell.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-39 | At 100%, press ⌘+ once; go back to 100% and click plus once | Both show 110%; text, icons, controls and spacing grow together | By hand in the app |
| E01-REQ-39, keys | On the U.S. keyboard press ⌘ with the = key, with and without Shift, and ⌘ with + on a number pad | Each press is one step up | By hand in the app |
| E01-REQ-39, upper limit | Press ⌘+ until nothing changes, then once more | It stops at 200%, plus is disabled, and the extra press types nothing | By hand in the app |
| E01-REQ-40 | At 100%, press ⌘− once; go back to 100% and click minus once | Both show 90%, and everything shrinks together | By hand in the app |
| E01-REQ-40, lower limit | Press ⌘− until nothing changes, then once more | It stops at 70%, minus is disabled, and the extra press types nothing | By hand in the app |
| E01-REQ-39 and 40, there and back | Go from 100% up to 200%, down to 70% and back to 100% step by step | Every step is exactly 10 points, and 100% looks as it did at the start | Self-check, and by hand for the look |
| E01-REQ-41 | Press ⌘0 at 70%, at 150% and at 200% | 100% each time, in all open windows | By hand in the app |
| E01-REQ-41, already there | Press ⌘0 at 100% | Nothing changes | By hand in the app |
| E01-REQ-42, tabs and projects | Zoom to 130%, then switch between chats, a terminal tab, a new chat and two projects | All are at 130%, and the title bar always shows 130% | By hand in the app |
| E01-REQ-42, open windows | Open settings and the sign-in window, then zoom from each window in turn | All windows change together at once, whichever one is in front | By hand in the app |
| E01-REQ-42, new window | Zoom to 130%, then open settings, the sign-in window and a new tab | They open at 130%, and nothing is cut off | By hand in the app |
| E01-REQ-42, menus and cards | At 150% open the account, model, effort and project menus, a suggestion list and an approval card | All are at 150%, fully visible and usable | By hand in the app |
| E01-REQ-42, launcher | Zoom the workspace to 130%, quit, open the launcher; zoom there to 120%, close it and open the workspace | The launcher opens at 130% and the workspace at 120%. The shortcuts work in both | By hand in the app |
| E01-REQ-42, restart | Zoom to 130%, quit and reopen | The app opens at 130% | By hand in the app |
| E01-REQ-42, saved value | Start with no saved zoom, with 0, −50, 9999 and 113, and with text in its place | No crash. Missing or unreadable gives 100%, other values the nearest allowed step. Accounts, recent projects and favourites are kept | Self-check |
| E01-REQ-42, narrow window | At 200% make the workspace and the launcher as small as they go | Crowded controls wrap or scroll. Send, stop, the zoom buttons and all menus can still be reached | By hand in the app |
| E01-REQ-42, long names | At 200% open many tabs and a project with a very long name | Names are shortened, and the zoom control stays visible | By hand in the app |
| E01-REQ-42, window size | Zoom up and down in a normal and in a full-screen window | The window keeps its size and place | By hand in the app |
| E01-REQ-42, draft | Type two lines, select a word in the middle, zoom three steps, then type | Text, line breaks and selection stay; typing replaces the selected word; no +, − or 0 appears | By hand in the app |
| E01-REQ-42, input method | Start an accented letter with ⌥E, press ⌘+, then type e | The letter é appears, and the zoom changed | By hand in the app |
| E01-REQ-42, transcript | Scroll to the middle of a long chat, then zoom | The same passage stays in view and the message box keeps its text | By hand in the app |
| E01-REQ-42, running answer | Zoom several times while Claude writes and while Codex writes | The answer continues without a gap and stays at the end if it was there | By hand in the app |
| E01-REQ-42, terminal input | Type half a command in a terminal tab, zoom three steps, then finish it and press Return | The command runs exactly as typed; the shell received nothing else | By hand in the app |
| E01-REQ-42, running program | Zoom while `top` and then an editor run in the terminal | The program keeps running and redraws to the new number of rows and columns | By hand in the app |
| E01-REQ-42, terminal text | Zoom with several screens of earlier output | The earlier output is still there. A selection in the terminal may be lost | By hand in the app |
| E01-REQ-42, zoom control focus | Click plus with the cursor in a draft and then in a terminal | The cursor stays there, and typing continues | By hand in the app |
| E01-REQ-42, held key | Hold ⌘+ for three seconds in a long chat | The zoom goes up step by step to 200%, and the app stays responsive | By hand in the app |
| E01-REQ-42, themes | Zoom with a Claude, a Codex and a terminal tab open | Every tab keeps its provider's logo and colours | By hand in the app |
| Design | Compare the title bar and the hint row of a new chat at 100% with the three frames | The control "− 100% +" sits at the right of the title bar, and the hints name ⌘+ and ⌘− | By hand in the app |
| VoiceOver | Go to the zoom control with VoiceOver, then zoom | It reads "Zoom out", "Zoom in" and the current percentage, and names a disabled button as dimmed | By hand in the app |
| Other shortcuts | At 130% use ⌘1, ⌘N, ⌘T, ⌘W, ⌘ with the comma key, and ⌘↩ | They work as before | By hand in the app |
| INV-1 | Type a made-up word in a draft, zoom, quit, then search `preferences.json` in `~/.config/session-composer/` for it | No match. The file holds only the zoom as a new entry | By hand |
| INV-6 | Zoom in a Codex tab and in a terminal tab, then ask for the account and the folder | Both are the ones the tab shows | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen, at the saved zoom, and can start a session | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Mansour checks by hand. Try ⌘+ and ⌘− repeatedly with focus in a draft, transcript and terminal. Check the percentage and buttons agree across tabs, projects, settings and launcher. Open another window. Press ⌘0 and verify 100% everywhere. No input reaches the shell or changes the draft.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (03a New Session / Claude)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1780 (Codex New Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1836 (03c New Session / Copilot)

## Notes

- Decision: 2026-12-26 — The zoom has steps of 10 points, from 70% to 200%. The frames show only 100%.
- Decision: 2026-12-26 — The zoom is remembered after a restart, in AgentPier's preferences file. The launcher and the workspace never run at the same time, so they can share it only if it is saved.
- Decision: 2026-12-26 — The Mac's own parts and the text version of the launcher are not scaled.
- Checked in the code: ⌘+, ⌘− and ⌘0 are free. On the U.S. keyboard + needs Shift, so ⌘ with the = key must work too.
- Checked in the code: the launcher has its own shortcut handling and menu, separate from the workspace.
- For the builder: sizes are fixed values in `Theme`, plus about 20 font sizes set directly in views. The message box and the terminal set their own fonts.
- For the builder: SwiftTerm clears the selection when its font changes. The case "terminal text" allows that.
